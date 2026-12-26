import AppKit

@main
enum MenuTests {
    @MainActor static func main() {
        // Building the menu reads and writes no live settings.
        _ = NSApplication.shared
        let controller = MenuController()
        let quit = controller.menu.items.last!
        precondition(controller.menu.title == "AmpBull")
        // Quit must reach the controller, not NSApp, so it can be told apart from logout and restart.
        precondition(quit.target === controller && quit.action == #selector(NSApplication.terminate(_:)))
        precondition(quit.keyEquivalent == "q" && quit.keyEquivalentModifierMask == .command)

        for (image, filled) in [(BullIcon.active, true), (BullIcon.released, false)] {
            precondition(image.isTemplate && image.size == NSSize(width: 18, height: 18))
            let reps = image.representations.compactMap { $0 as? NSBitmapImageRep }
            precondition(reps.map(\.pixelsWide).sorted() == [18, 36])
            for rep in reps {
                let center = rep.pixelsWide / 2
                precondition(rep.pixelsWide == rep.pixelsHigh && rep.size == image.size)
                precondition(rep.colorAt(x: 0, y: 0)?.alphaComponent == 0)
                precondition(rep.colorAt(x: center, y: center)?.alphaComponent == (filled ? 1 : 0))
            }
        }

        func state(_ source: PowerSource, disabled: Bool?, automatic: Bool = true, owned: Bool = false,
                   lidClosed: Bool? = false, canChange: Bool = true, thermal: ProcessInfo.ThermalState = .nominal) -> MenuState {
            MenuState(machine: Machine(source: source, lidClosed: lidClosed, sleepDisabled: disabled, thermal: thermal),
                      automatic: automatic, ownsSleep: owned, canChange: canChange)
        }

        let active = state(.ac, disabled: true, owned: true)
        precondition(active.status.title == "Keeping Mac awake" && active.status.detail == "AC power")
        precondition(active.keepingAwake && !active.releaseConfirmed)
        precondition(state(.ac, disabled: true, owned: true, lidClosed: true).status.title == active.status.title)
        let waiting = state(.ac, disabled: false)
        for pending in [waiting, state(.ac, disabled: false, owned: true),
                        state(.ac, disabled: false, automatic: false, owned: true),
                        state(.battery, disabled: false, owned: true)] {
            precondition(!pending.releaseConfirmed && pending.status.symbol == "clock")
            precondition(pending.status.title == "Change pending")
            controller.display(pending)
            precondition(!controller.menu.items[0].title.contains("Sleep allowed"))
        }
        let battery = state(.battery, disabled: false)
        precondition(battery.status.detail == "Battery" && battery.status.title == "Sleep allowed")
        let unplugged = state(.battery, disabled: true, owned: true)
        precondition(unplugged.status.title == "Sleep still disabled" && !unplugged.releaseConfirmed)
        let external = state(.ac, disabled: true)
        precondition(external.status.title == "Sleep disabled elsewhere")
        let unknown = state(.ac, disabled: nil, automatic: false)
        precondition(unknown.status.title == "Sleep status unknown" && !unknown.releaseConfirmed)
        let noPowerReading = state(.unknown, disabled: false, automatic: false)
        precondition(noPowerReading.status.symbol == "questionmark.circle" && !noPowerReading.releaseConfirmed)
        let noLidReading = state(.ac, disabled: true, owned: true, lidClosed: nil)
        precondition(noLidReading.status.title == "Lid state unknown" && noLidReading.status.symbol != active.status.symbol)
        for inactive in [waiting, battery, unplugged, external, unknown, noPowerReading, noLidReading,
                         state(.ac, disabled: true, automatic: false, owned: true)] {
            precondition(!inactive.keepingAwake)
        }
        precondition(!state(.ac, disabled: false, automatic: false, lidClosed: nil).releaseConfirmed)
        precondition(!state(.ac, disabled: true, automatic: false).releaseConfirmed)
        for unknown in [state(.unknown, disabled: false, owned: true),
                        state(.ac, disabled: false, owned: true, lidClosed: nil)] {
            precondition(!unknown.status.detail.contains("Sleep allowed"))
        }
        let released = state(.ac, disabled: false, automatic: false)
        precondition(released.releaseConfirmed && released.status.title == "Sleep allowed")

        for heat in [ProcessInfo.ThermalState.serious, .critical] {
            let hot = state(.ac, disabled: false, thermal: heat)
            precondition(hot.status.title == "Paused for cooling" && hot.status.detail == "AC power · Sleep allowed")
            precondition(hot.nextSample(after: 0, observing: true, quitting: false) == nil)
            precondition(hot.needsRelease(explicitQuit: true) && !hot.needsRelease(explicitQuit: false))
            controller.display(hot)
            precondition(controller.menu.items[2].state == .on && quit.title == "Quit and Allow Sleep")
            for disabled in [true, false] {
                let releasing = state(.ac, disabled: disabled, owned: true, thermal: heat)
                precondition(!releasing.keepingAwake)
                precondition(releasing.status.title == "Pausing for cooling")
                precondition(releasing.status.detail == (disabled ? "AC power · Sleep still disabled" : "AC power · Change pending"))
                precondition(releasing.nextSample(after: 0, observing: true, quitting: false) == 1)
                precondition(releasing.nextSample(after: 3, observing: true, quitting: false) == nil)
                precondition(releasing.nextSample(after: 3, observing: true, quitting: true) == 1)
            }
            let foreign = state(.ac, disabled: true, thermal: heat)
            precondition(foreign.status.title == external.status.title)
            precondition(foreign.nextSample(after: 0, observing: true, quitting: false) == nil)
            controller.display(foreign)
            precondition(quit.title == "Quit AmpBull")
            precondition(state(.ac, disabled: nil, thermal: heat).status.title == unknown.status.title)
            precondition(state(.ac, disabled: true, owned: true, lidClosed: nil, thermal: heat).status.title == noLidReading.status.title)
            precondition(state(.battery, disabled: false, thermal: heat).status == battery.status)
            precondition(state(.ac, disabled: false, automatic: false, thermal: heat).releaseConfirmed)
        }
        let cooled = state(.ac, disabled: false, thermal: .fair)
        precondition(cooled.status == waiting.status && cooled.nextSample(after: 0, observing: true, quitting: false) == 1)
        precondition(state(.ac, disabled: true, owned: true, thermal: .fair).status == active.status)

        // Explicit Quit by the installing user releases a selection or a claim.
        precondition(active.needsRelease(explicitQuit: true))
        precondition(waiting.needsRelease(explicitQuit: true))
        precondition(state(.ac, disabled: true, automatic: false, owned: true).needsRelease(explicitQuit: true))
        precondition(!state(.ac, disabled: false, automatic: false).needsRelease(explicitQuit: true))
        // Logout, shutdown and restart keep the saved selection.
        precondition(!active.needsRelease(explicitQuit: false) && !waiting.needsRelease(explicitQuit: false))
        // Another account and an uninstalled app never try, and can always quit.
        precondition(!state(.ac, disabled: true, owned: true, canChange: false).needsRelease(explicitQuit: true))
        precondition(!state(.ac, disabled: nil, automatic: false, canChange: false).needsRelease(explicitQuit: true))

        // Healthy observers leave settled states idle. Only a failed observer needs a slow fallback.
        for settled in [active, battery, external, state(.ac, disabled: false, automatic: false)] {
            precondition(settled.nextSample(after: 0, observing: true, quitting: false) == nil)
            precondition(settled.nextSample(after: 0, observing: false, quitting: false) == 60)
        }
        for pending in [waiting, state(.ac, disabled: false, owned: true), unplugged, unknown] {
            precondition(pending.nextSample(after: 0, observing: true, quitting: false) == 1)
            precondition(pending.nextSample(after: 1, observing: true, quitting: false) == 3)
            precondition(pending.nextSample(after: 2, observing: true, quitting: false) == 7)
            precondition(pending.nextSample(after: 3, observing: true, quitting: false) == nil)
            precondition(pending.nextSample(after: 3, observing: false, quitting: false) == 60)
            precondition(pending.nextSample(after: 3, observing: true, quitting: true) == 1)
        }

        withExtendedLifetime(controller) {}
        print("Menu state checks passed")
    }
}
