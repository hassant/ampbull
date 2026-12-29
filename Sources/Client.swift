import Foundation

struct PowerReport {
    let machine: Machine
    let automatic: Bool
    let ownsSleep: Bool

    static func read() -> Self {
        Self(machine: .read(), automatic: Mode.automatic, ownsSleep: Mode.ownsSleep)
    }

    func confirms(_ requested: Bool) -> Bool {
        guard automatic == requested else { return false }
        if requested {
            guard machine.source != .unknown, machine.lidClosed != nil else { return false }
            if machine.source == .ac && !machine.heatBlocked { return ownsSleep && machine.sleepDisabled == true }
        }
        return !ownsSleep && machine.sleepDisabled == false
    }

    var text: String {
        let lid = machine.lidClosed.map { $0 ? "closed" : "open" } ?? "unknown"
        let live = machine.sleepDisabled.map { $0 ? "on" : "off" } ?? "unknown"
        let pause = automatic && machine.heatBlocked ? " (Automatic paused)" : ""
        return """
        Mode: \(automatic ? "Automatic (AC only)" : "Off")
        Power: \(machine.source.rawValue)
        Lid: \(lid)
        Thermal state: \(machine.thermalDescription.lowercased())\(pause)
        Sleep override: \(live)
        AmpBull claim: \(ownsSleep ? "yes" : "no")
        """
    }
}

#if !TESTING
@main
enum Client {
    static func fail(_ message: String, code: Int32 = 1) -> Never {
        FileHandle.standardError.write(Data((message + "\n").utf8))
        exit(code)
    }

    @MainActor static func main() {
        let args = CommandLine.arguments.dropFirst().filter { !$0.hasPrefix("-psn_") }
        if args.isEmpty && !CommandLine.arguments[0].hasSuffix("ampbull") {
            runMenu()
            return
        }
        let usage = "Usage: ampbull [status|auto|off|--version]"
        guard args.count <= 1 else { fail(usage, code: 64) }
        let command = args.first ?? "status"
        switch command {
        case "--help", "-h": print(usage)
        case "--version":
            // Through the CLI symlink, Bundle.main can describe the bin directory instead of AmpBull.app.
            let app = Bundle.main.executableURL?.resolvingSymlinksInPath()
                .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            guard let app, let info = Bundle(url: app)?.infoDictionary,
                  let version = info["CFBundleShortVersionString"] as? String,
                  let build = info["CFBundleVersion"] as? String else {
                fail("AmpBull version unavailable. Run the executable inside AmpBull.app.")
            }
            print("AmpBull \(version) (\(build))")
        case "status":
            if Mode.owner == nil { print("Power service not configured") }
            print(PowerReport.read().text)
        case "auto", "off":
            let on = command == "auto"
            do { try Mode.setAutomatic(on) } catch { fail(error.localizedDescription) }
            let deadline = DispatchTime.now() + .seconds(12)
            repeat {
                let report = PowerReport.read()
                if report.confirms(on) { print(report.text); return }
                Thread.sleep(forTimeInterval: 0.2)
            } while DispatchTime.now() < deadline
            fail("Power change not confirmed. Keep the lid open.\n" + PowerReport.read().text)
        default: fail(usage, code: 64)
        }
    }
}
#endif
