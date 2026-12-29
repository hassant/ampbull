import AppKit
import Darwin
import IOKit.ps
import notify

struct MenuState: Equatable {
    let machine: Machine
    let automatic: Bool
    let ownsSleep: Bool
    let canChange: Bool

    static func read() -> Self {
        Self(machine: .read(), automatic: Mode.automatic, ownsSleep: Mode.ownsSleep, canChange: Mode.owner == geteuid())
    }

    var sensorsKnown: Bool { machine.source != .unknown && machine.lidClosed != nil && machine.sleepDisabled != nil }

    var releaseConfirmed: Bool { sensorsKnown && !automatic && !ownsSleep && machine.sleepDisabled == false }

    var keepingAwake: Bool {
        automatic && ownsSleep && machine.source == .ac && machine.lidClosed != nil
            && machine.sleepDisabled == true && !machine.heatBlocked
    }

    func needsRelease(explicitQuit: Bool) -> Bool {
        explicitQuit && canChange && (automatic || ownsSleep)
    }

    func nextSample(after retries: Int, observing: Bool, quitting: Bool) -> TimeInterval? {
        if quitting { return 1 }
        let requestingAwake = automatic && machine.source == .ac && !machine.heatBlocked
        let pending = requestingAwake ? machine.sleepDisabled == false : ownsSleep
        if pending || !sensorsKnown {
            // The claim can arrive before the live setting. Never poll indefinitely on a failed change.
            let delays: [TimeInterval] = [1, 3, 7]
            if delays.indices.contains(retries) { return delays[retries] }
        }
        return observing ? nil : 60
    }

    var status: (symbol: String, title: String, detail: String) {
        let power = machine.source.rawValue
        let cooling = automatic && machine.source == .ac && machine.heatBlocked
        let hot = machine.thermal == .serious || machine.thermal == .critical
        let context = cooling && hot ? "\(power) · High temperature" : power
        guard let disabled = machine.sleepDisabled else { return ("questionmark.circle", "Sleep status unknown", context) }
        let switchOff = ownsSleep ? "Change pending" : "Sleep allowed"
        if machine.lidClosed == nil {
            let sleep = disabled && !ownsSleep ? "Sleep disabled elsewhere" : (disabled ? "Sleep disabled" : switchOff)
            return ("questionmark.circle", "Lid state unknown", "\(power) · \(sleep)")
        }
        if disabled && !ownsSleep { return ("exclamationmark.triangle", "Sleep disabled elsewhere", context) }
        if machine.source == .unknown {
            return ("questionmark.circle", power, disabled ? "Sleep still disabled" : switchOff)
        }
        if cooling {
            let detail = "\(power) · \(disabled ? "Sleep still disabled" : switchOff)"
            guard hot else { return ("questionmark.circle", "Thermal state unknown", detail) }
            return ownsSleep ? ("clock", "Pausing for cooling", detail)
                             : ("thermometer", "Paused for cooling", detail)
        }
        if keepingAwake { return ("sun.max.fill", "Keeping Mac awake", power) }
        if ownsSleep || (automatic && machine.source == .ac) {
            return ("clock", disabled ? "Sleep still disabled" : "Change pending", power)
        }
        return ("moon", "Sleep allowed", power)
    }
}

@MainActor
final class MenuController: NSObject, NSApplicationDelegate, NSMenuDelegate {
    let menu = NSMenu(title: "AmpBull")
    private let header = NSMenuItem()
    private let automatic = NSMenuItem(title: "Automatic (AC Only)", action: #selector(selectMode), keyEquivalent: "")
    private let normal = NSMenuItem(title: "Allow Normal Sleep", action: #selector(selectMode), keyEquivalent: "")
    private let details = NSMenuItem(title: "Show Power Details", action: #selector(togglePowerDetails), keyEquivalent: "")
    private let quit = NSMenuItem(title: "", action: #selector(terminate(_:)), keyEquivalent: "q")
    private static let showPowerDetailsKey = "showPowerDetails"
    private let defaults: UserDefaults
    private var item: NSStatusItem?
    private var previous: MenuState?
    private var lastHeader: (symbol: String, summary: String, active: Bool)?
    private var explicitQuit = false
    private var releaseDeadline: TimeInterval?
    private var powerToken: Int32 = -1
    private var thermalObserver: NSObjectProtocol?
    private var wakeObserver: NSObjectProtocol?
    private var modeEvents: [String: DispatchSourceFileSystemObject] = [:]
    private var observing: Bool { powerToken >= 0 && modeEvents.count == 2 }
    private var timer: Timer?
    private var retries = 0

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        super.init()
        let about = NSMenuItem(title: "About AmpBull", action: #selector(showAbout), keyEquivalent: "")
        let help = NSMenuItem(title: "AmpBull Help", action: #selector(openHelp), keyEquivalent: "")
        header.isEnabled = false
        details.state = defaults.bool(forKey: Self.showPowerDetailsKey) ? .on : .off
        for item in [automatic, normal, details, about, help, quit] { item.target = self }
        menu.autoenablesItems = false
        menu.items = [header, .separator(), automatic, normal, .separator(), details, about, help, .separator(), quit]
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        item?.menu = menu
        menu.delegate = self
        refresh()
    }

    private func observeChanges() {
        // Coalesce wake, power, thermal and mode changes while the service updates the live setting.
        let changed = { [weak self] in
            self?.retries = 0
            self?.scheduleSample(in: 1)
        }
        if powerToken < 0 {
            let result = notify_register_dispatch(kIOPSNotifyPowerSource, &powerToken, .main) { _ in changed() }
            if result != NOTIFY_STATUS_OK { powerToken = -1 }
        }
        if thermalObserver == nil { thermalObserver = Machine.observeThermal(on: .main, changed) }
        if wakeObserver == nil {
            wakeObserver = NSWorkspace.shared.notificationCenter.addObserver(
                forName: NSWorkspace.didWakeNotification, object: nil, queue: .main
            ) { _ in
                _ = notify_post(Mode.wakeHint)
                changed()
            }
        }
        guard let user = Mode.owner, user == geteuid() else { return }
        for (path, owner) in [(Mode.control, user), (Mode.base, uid_t(0))] where modeEvents[path] == nil {
            let fd = open(path, O_EVTONLY | O_NOFOLLOW | O_DIRECTORY | O_CLOEXEC)
            guard fd >= 0 else { continue }
            var info = stat()
            guard fstat(fd, &info) == 0, info.st_uid == owner, info.st_mode & 0o022 == 0 else {
                close(fd)
                continue
            }
            let events = DispatchSource.makeFileSystemObjectSource(
                fileDescriptor: fd, eventMask: [.write, .attrib, .rename, .delete, .revoke], queue: .main
            )
            events.setEventHandler { [weak self] in
                guard let self, let source = self.modeEvents[path] else { return }
                if !source.data.isDisjoint(with: [.rename, .delete, .revoke, .attrib]) {
                    self.modeEvents.removeValue(forKey: path)?.cancel()
                    if path == Mode.base { self.modeEvents.removeValue(forKey: Mode.control)?.cancel() }
                }
                changed()
            }
            events.setCancelHandler { close(fd) }
            modeEvents[path] = events
            events.resume()
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        timer?.invalidate()
        if let thermalObserver { NotificationCenter.default.removeObserver(thermalObserver) }
        if let wakeObserver { NSWorkspace.shared.notificationCenter.removeObserver(wakeObserver) }
        for events in modeEvents.values { events.cancel() }
        if powerToken >= 0 { notify_cancel(powerToken) }
    }

    func menuNeedsUpdate(_ menu: NSMenu) { refresh() }

    func display(_ state: MenuState) {
        guard state != previous else { return }
        if state.canChange != previous?.canChange || state.automatic != previous?.automatic {
            automatic.state = state.canChange && state.automatic ? .on : .off
            normal.state = state.canChange && !state.automatic ? .on : .off
            automatic.isEnabled = state.canChange
            normal.isEnabled = state.canChange
        }
        let quitTitle = state.canChange && state.sensorsKnown && (state.ownsSleep || state.machine.sleepDisabled == false)
            ? "Quit and Allow Sleep" : "Quit AmpBull"
        if quit.title != quitTitle { quit.title = quitTitle }
        previous = state
        displayHeader(state)
    }

    private func displayHeader(_ state: MenuState) {
        let status = state.status
        let detail = state.canChange ? status.detail : "\(status.detail) · Controls unavailable"
        var secondary = [detail]
        if details.state == .on {
            let lid = state.machine.lidClosed.map { $0 ? "Closed" : "Open" } ?? "Unknown"
            secondary.append("Lid: \(lid) · Thermal: \(state.machine.thermalDescription)")
        }
        let summary = ([status.title] + secondary).joined(separator: ", ")
        let content = (symbol: status.symbol, summary: summary, active: state.keepingAwake)
        if let lastHeader, lastHeader == content { return }
        lastHeader = content
        let image = NSImage(systemSymbolName: status.symbol, accessibilityDescription: nil)
        image?.isTemplate = true
        item?.button?.image = content.active ? BullIcon.active : BullIcon.released
        item?.button?.toolTip = "AmpBull: \(summary)"
        item?.button?.setAccessibilityLabel("AmpBull, \(summary)")
        item?.button?.setAccessibilityHelp("Lock the screen manually with Control-Command-Q.")

        let title = NSTextField(labelWithString: status.title)
        title.font = .systemFont(ofSize: NSFont.menuFont(ofSize: 0).pointSize, weight: .semibold)
        let labels = NSStackView(views: [title])
        labels.orientation = .vertical
        labels.alignment = .leading
        labels.spacing = 2
        for line in secondary + ["Lock manually with ⌃⌘Q"] {
            let label = NSTextField(labelWithString: line)
            label.font = .systemFont(ofSize: NSFont.smallSystemFontSize)
            label.textColor = .secondaryLabelColor
            labels.addArrangedSubview(label)
        }
        let icon = NSImageView()
        icon.image = image?.withSymbolConfiguration(.init(pointSize: 18, weight: .medium))
        icon.contentTintColor = .labelColor
        let row = NSStackView(views: [icon, labels])
        row.translatesAutoresizingMaskIntoConstraints = true
        row.edgeInsets = NSEdgeInsets(top: 0, left: 14, bottom: 0, right: 14)
        let size = row.fittingSize
        row.setFrameSize(NSSize(width: ceil(size.width), height: ceil(size.height) + 12))
        row.setAccessibilityElement(true)
        row.setAccessibilityRole(.staticText)
        header.title = "\(summary). Lock the screen manually with Control-Command-Q."
        row.setAccessibilityLabel(header.title)
        header.view = row
    }

    @objc private func togglePowerDetails(_ sender: NSMenuItem) {
        let show = sender.state != .on
        sender.state = show ? .on : .off
        defaults.set(show, forKey: Self.showPowerDetailsKey)
        if let previous { displayHeader(previous) }
    }

    @objc private func showAbout(_ sender: NSMenuItem) {
        if #available(macOS 14.0, *) { NSApp.activate() }
        else { NSApp.activate(ignoringOtherApps: true) }
        NSApp.orderFrontStandardAboutPanel(sender)
    }

    @objc private func openHelp(_ sender: NSMenuItem) {
        let address = "https://github.com/hassant/ampbull/blob/main/docs/help.md"
        if let url = URL(string: address), NSWorkspace.shared.open(url) { return }
        report("Could not open AmpBull Help. Open this address in your browser:\n\(address)")
    }

    @objc private func selectMode(_ sender: NSMenuItem) {
        do { try Mode.setAutomatic(sender === automatic) }
        catch { report(error.localizedDescription) }
        refresh()
    }

    private func scheduleSample(in delay: TimeInterval) {
        if let timer, timer.isValid, timer.fireDate.timeIntervalSinceNow <= delay { return }
        timer?.invalidate()
        let sample = Timer(timeInterval: delay, target: self, selector: #selector(refresh), userInfo: nil, repeats: false)
        sample.tolerance = delay * 0.1
        timer = sample
        RunLoop.main.add(sample, forMode: .common)
        RunLoop.main.add(sample, forMode: .modalPanel)
    }

    // Only the menu command (including Command-Q) opts out. Logout and restart preserve the selection.
    // The name "terminate:" keeps AppKit's standard Quit image; a different selector drops it.
    @objc private func terminate(_ sender: NSMenuItem) {
        explicitQuit = true
        defer { explicitQuit = false }
        NSApp.terminate(sender)
    }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        if releaseDeadline != nil { return .terminateLater }
        let before = MenuState.read()
        guard before.needsRelease(explicitQuit: explicitQuit) else { return .terminateNow }
        explicitQuit = false
        do { try Mode.setAutomatic(false) }
        catch {
            report(error.localizedDescription)
            return .terminateCancel
        }
        let after = MenuState.read()
        display(after)
        if after.releaseConfirmed { return .terminateNow }
        // An existing external override is not ours to release. The command says “Quit AmpBull”.
        if !before.ownsSleep && !after.ownsSleep && before.machine.sleepDisabled == true { return .terminateNow }
        releaseDeadline = ProcessInfo.processInfo.systemUptime + 12
        scheduleSample(in: 1)
        return .terminateLater
    }

    @objc private func refresh(_ fired: Timer? = nil) {
        if fired != nil {
            timer = nil
            retries += 1
        }
        if !observing { observeChanges() }
        let state = MenuState.read()
        if state != previous { retries = 0 }
        display(state)
        if let deadline = releaseDeadline, state.releaseConfirmed || ProcessInfo.processInfo.systemUptime >= deadline {
            releaseDeadline = nil
            NSApp.reply(toApplicationShouldTerminate: state.releaseConfirmed)
            if state.releaseConfirmed { return }
            report("Could not confirm that sleep is allowed. AmpBull is still running. Check the sleep status before quitting again.")
        }
        if let delay = state.nextSample(after: retries, observing: observing, quitting: releaseDeadline != nil) {
            scheduleSample(in: delay)
        } else {
            timer?.invalidate()
            timer = nil
        }
    }

    private func report(_ message: String) {
        let alert = NSAlert()
        alert.messageText = "AmpBull"
        alert.informativeText = message
        alert.runModal()
    }
}

@MainActor
func runMenu() {
    let app = NSApplication.shared
    app.setActivationPolicy(.accessory)
    let controller = MenuController()
    app.delegate = controller
    withExtendedLifetime(controller) { app.run() }
}
