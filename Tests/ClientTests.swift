import Foundation

@main
enum ClientTests {
    static func main() throws {
        func report(_ source: PowerSource, _ live: Bool?, _ owned: Bool,
                    automatic: Bool = true, lid: Bool? = false,
                    thermal: ProcessInfo.ThermalState = .nominal) -> PowerReport {
            PowerReport(machine: Machine(source: source, lidClosed: lid, sleepDisabled: live, thermal: thermal),
                        automatic: automatic, ownsSleep: owned)
        }
        precondition(report(.ac, true, true).confirms(true))
        precondition(report(.battery, false, false).confirms(true))
        precondition(report(.ac, false, false, automatic: false).confirms(false))
        precondition(!report(.ac, true, false).confirms(true))
        precondition(!report(.ac, true, true, lid: nil).confirms(true))
        precondition(!report(.unknown, false, false).confirms(true))
        precondition(!report(.battery, true, true).confirms(true))
        precondition(!report(.battery, false, true, automatic: false).confirms(false))
        precondition(!report(.battery, nil, false, automatic: false).confirms(false))
        precondition(!report(.ac, true, false, automatic: false).confirms(false))
        precondition(report(.unknown, nil, false, lid: nil).text.contains("Sleep override: unknown"))
        for (heat, label) in [(ProcessInfo.ThermalState.nominal, "Nominal"), (.fair, "Fair"),
                              (.serious, "Serious"), (.critical, "Critical")] {
            let sample = report(.ac, false, false, thermal: heat)
            precondition(sample.machine.thermalDescription == label)
            precondition(sample.text.contains("Thermal state: \(label.lowercased())"))
        }
        for heat in [ProcessInfo.ThermalState.serious, .critical] {
            let paused = report(.ac, false, false, thermal: heat)
            precondition(paused.confirms(true) && paused.text.contains("Automatic paused"))
            precondition(!report(.ac, true, true, thermal: heat).confirms(true))
            precondition(!report(.ac, false, true, thermal: heat).confirms(true))
            precondition(!report(.ac, true, false, thermal: heat).confirms(true))
            precondition(!report(.ac, false, false, automatic: false, thermal: heat).text.contains("Automatic paused"))
        }
        precondition(report(.ac, true, true, thermal: .fair).confirms(true))
        precondition(!report(.ac, false, false, thermal: .fair).confirms(true))

        let fm = FileManager.default
        let dir = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try fm.createDirectory(at: dir, withIntermediateDirectories: false, attributes: [.posixPermissions: 0o700])
        defer { try? fm.removeItem(at: dir) }
        let link = dir.appendingPathComponent("link")
        try fm.createSymbolicLink(at: link, withDestinationURL: dir)
        precondition(Mode.directoryOwner(dir.path) == geteuid())
        precondition(Mode.directoryOwner(link.path) == nil)
        try fm.setAttributes([.posixPermissions: 0o777], ofItemAtPath: dir.path)
        precondition(Mode.directoryOwner(dir.path) == nil)
        print("PASS mode confirmations and control path protections")
    }
}
