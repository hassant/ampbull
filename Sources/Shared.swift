import Darwin
import Foundation
import IOKit
import IOKit.ps

enum PowerSource: String {
    case ac = "AC power"
    case battery = "Battery"
    case unknown = "Power unknown"

    // Charging can be paused while the adapter still powers the Mac.
    static func read() -> Self {
        guard let info = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let value = IOPSGetProvidingPowerSourceType(info)?.takeUnretainedValue() else { return .unknown }
        switch value as String {
        case kIOPMACPowerKey: return .ac
        case kIOPMBatteryPowerKey: return .battery
        default: return .unknown
        }
    }
}

struct Machine: Equatable {
    let source: PowerSource
    let lidClosed: Bool?
    let sleepDisabled: Bool?
    let thermal: ProcessInfo.ThermalState

    var heatBlocked: Bool { thermal != .nominal && thermal != .fair }

    var thermalDescription: String {
        switch thermal {
        case .nominal: return "Nominal"
        case .fair: return "Fair"
        case .serious: return "Serious"
        case .critical: return "Critical"
        @unknown default: return "Unknown"
        }
    }

    static func observeThermal(on queue: OperationQueue?, _ changed: @escaping () -> Void) -> NSObjectProtocol {
        // Foundation requires a first read before it will send thermal notifications.
        _ = ProcessInfo.processInfo.thermalState
        return NotificationCenter.default.addObserver(
            forName: ProcessInfo.thermalStateDidChangeNotification, object: nil, queue: queue
        ) { _ in changed() }
    }

    static func read() -> Self {
        let domain = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("IOPMrootDomain"))
        defer { if domain != 0 { IOObjectRelease(domain) } }
        func flag(_ key: String) -> Bool? {
            guard domain != 0, let value = IORegistryEntryCreateCFProperty(
                domain, key as CFString, kCFAllocatorDefault, 0
            )?.takeRetainedValue(), CFGetTypeID(value) == CFBooleanGetTypeID() else { return nil }
            return value as? Bool
        }
        return Self(source: .read(), lidClosed: flag("AppleClamshellState"), sleepDisabled: flag("SleepDisabled"),
                    thermal: ProcessInfo.processInfo.thermalState)
    }
}

// The user controls only an empty opt-in directory. The service never opens user-provided files.
enum Mode {
    static let base = "/private/var/db/com.hassant.ampbull"
    static let control = base + "/control"
    static let enabled = control + "/automatic"
    static let claim = base + "/owned"
    static let wakeHint = "com.hassant.ampbull.did-wake"

    static func directoryOwner(_ path: String) -> uid_t? {
        var info = stat()
        guard lstat(path, &info) == 0, info.st_mode & S_IFMT == S_IFDIR,
              info.st_mode & 0o022 == 0 else { return nil }
        return info.st_uid
    }

    static var owner: uid_t? {
        guard directoryOwner(base) == 0, let user = directoryOwner(control), user != 0 else { return nil }
        return user
    }

    static var automatic: Bool {
        guard let user = owner else { return false }
        return directoryOwner(enabled) == user
    }

    static var ownsSleep: Bool { directoryOwner(base) == 0 && directoryOwner(claim) == 0 }

    static func setAutomatic(_ on: Bool) throws {
        guard owner == geteuid() else { throw ModeError.notOwner }
        if on == automatic { return }
        let result = on ? mkdir(enabled, 0o700) : rmdir(enabled)
        guard result == 0, automatic == on else { throw ModeError.writeFailed }
    }
}

enum ModeError: LocalizedError {
    case notOwner, writeFailed
    var errorDescription: String? {
        switch self {
        case .notOwner: return "Use the account that installed AmpBull."
        case .writeFailed: return "Could not change the power mode. Check the AmpBull installation."
        }
    }
}
