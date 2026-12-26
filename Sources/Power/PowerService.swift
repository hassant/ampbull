import Foundation

enum PowerClaim { case missing, owned, invalid }

protocol PowerIO {
    var claim: PowerClaim { get }
    var automatic: Bool { get }
    var machine: Machine { get }
    func makeClaim() -> Bool
    func removeClaim() -> Bool
    func saved() -> Bool?
    func setDisabled(_ disabled: Bool) -> Bool
    func sleepNow()
}

func savedSleepDisabled(_ output: String) -> Bool? {
    let lines = output.split(whereSeparator: \.isNewline).map { $0.trimmingCharacters(in: .whitespaces) }
    let headers = ["System-wide power settings:", "Currently in use:"]
    guard lines.first == headers[0], lines.filter({ headers.contains($0) }) == headers else { return nil }
    let rows = lines.filter { $0.lowercased().contains("sleepdisabled") }
    guard let row = rows.first else { return false } // A clean Mac can omit the key.
    let fields = row.split(whereSeparator: \.isWhitespace)
    guard rows.count == 1, fields.count == 2, fields[0] == "SleepDisabled" else { return nil }
    switch fields[1] {
    case "0": return false
    case "1": return true
    default: return nil
    }
}

private extension Machine {
    var readyForSleep: Bool { source == .battery && lidClosed == true && sleepDisabled == false }
}

final class PowerService {
    private enum State { case idle, holding, releasing }
    private let io: PowerIO
    private var state = State.idle
    private var skip = 0
    // nil means no request. At zero, keep checking on events and the normal idle timer.
    private var pendingSleepRetries: Int?
    private var idleSeconds = 5

    init(_ io: PowerIO) { self.io = io }

    // The timer covers missed events. Never wait a full idle interval to retry restoration.
    var fallbackSeconds: Int {
        if skip > 0 || state == .releasing { return 1 }
        return state == .holding ? 5 : idleSeconds
    }

    private func eligible(_ machine: Machine, disabled: Bool) -> Bool {
        machine.source == .ac && !machine.heatBlocked && machine.lidClosed != nil
            && machine.sleepDisabled == disabled && io.automatic
    }

    // powerd can apply a saved change after pmset exits. Never wait to enable after losing AC or overheating.
    private func readAfterWrite(_ disabled: Bool) -> Machine {
        var current = io.machine
        let deadline = DispatchTime.now() + .seconds(1)
        while current.sleepDisabled == !disabled && DispatchTime.now() < deadline {
            if disabled && !eligible(current, disabled: false) { break }
            Thread.sleep(forTimeInterval: 0.02)
            current = io.machine
        }
        return current
    }

    func tick() {
        if skip > 0 { skip -= 1; return }
        switch io.claim {
        case .invalid:
            if state == .holding { state = .releasing }
        case .owned:
            if state != .releasing, eligible(io.machine, disabled: true) {
                if state == .holding { return }
                // A restart can interrupt either half of a transition.
                if io.saved() == true, eligible(io.machine, disabled: true) {
                    state = .holding
                    return
                }
            }
            release()
        case .missing:
            if state != .idle { pendingSleepRetries = nil }
            state = .idle
            guard io.automatic else { pendingSleepRetries = nil; idleSeconds = 300; return }
            let initial = io.machine
            idleSeconds = initial.source == .battery ? 60 : 5
            checkPendingSleep(initial)
            guard eligible(initial, disabled: false) else { return }
            let preflight = io.saved()
            let fresh = io.machine
            if pendingSleepRetries != nil, cancelsSleep(fresh, saved: preflight) { pendingSleepRetries = nil }
            guard preflight == false, eligible(fresh, disabled: false), io.makeClaim() else {
                skip = 4
                return
            }
            pendingSleepRetries = nil
            let written = io.setDisabled(true)
            let saved = io.saved()
            if written, saved == true, eligible(readAfterWrite(true), disabled: true) {
                state = .holding
            } else {
                release()
                if state == .idle && pendingSleepRetries == nil { skip = 4 }
            }
        }
    }

    // Shutdown bypasses the polling delay. Failed releases take priority even if AC returns.
    @discardableResult
    func release() -> Bool {
        state = .releasing
        skip = 1
        switch io.claim {
        case .invalid: return false
        case .missing:
            state = .idle
            pendingSleepRetries = nil
            skip = 0
            return true
        case .owned: break
        }

        var current = io.machine
        var normal = false
        if current.sleepDisabled != true {
            let saved = io.saved()
            current = io.machine
            normal = saved == false && current.sleepDisabled == false
        }
        if !normal {
            // The lid can close while the old override is still in force. Decide after restoration.
            if current.sleepDisabled == true { pendingSleepRetries = 3 }
            // A failed command can still change one or both settings.
            _ = io.setDisabled(false)
            guard io.saved() == false else { return false }
            current = readAfterWrite(false)
            guard current.sleepDisabled == false else { return false }
        }
        guard io.removeClaim() else { return false }
        state = .idle
        // A stale claim at launch may have just been cleared on AC.
        let automatic = io.automatic
        idleSeconds = automatic ? 1 : 300
        skip = 0
        // Heat can release the override on AC before the same closed Mac is unplugged.
        if pendingSleepRetries != nil, current.readyForSleep {
            pendingSleepRetries = nil
            if io.machine.readyForSleep { io.sleepNow() }
        } else if !automatic || current.lidClosed != true {
            pendingSleepRetries = nil
        }
        return true
    }

    private func cancelsSleep(_ machine: Machine, saved: Bool?) -> Bool {
        machine.lidClosed == false || machine.sleepDisabled == true || saved == true || !io.automatic
    }

    private func checkPendingSleep(_ current: Machine) {
        guard let retries = pendingSleepRetries else { return }
        var fresh = current
        var saved: Bool?
        if current.readyForSleep {
            saved = io.saved()
            // Even a failed read can span a lid, power or override change.
            fresh = io.machine
        }
        if cancelsSleep(fresh, saved: saved) {
            pendingSleepRetries = nil
        } else if fresh.readyForSleep, saved == false {
            pendingSleepRetries = nil
            io.sleepNow()
        } else if fresh.source == .ac {
            idleSeconds = 5
        } else if retries > 0 {
            pendingSleepRetries = retries - 1
            idleSeconds = 1
        }
    }
}
