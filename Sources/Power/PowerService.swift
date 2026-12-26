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
    var closedOnBattery: Bool { source == .battery && lidClosed == true }
}

final class PowerService {
    private enum State { case idle, holding, releasing }
    private let io: PowerIO
    private var state = State.idle
    private var skip = 0
    private var pendingSleep = false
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
            if state != .idle { pendingSleep = false }
            state = .idle
            guard io.automatic else { pendingSleep = false; idleSeconds = 300; return }
            let initial = io.machine
            idleSeconds = initial.source == .battery ? 60 : 5
            checkPendingSleep(initial, justReleased: false)
            guard eligible(initial, disabled: false) else { return }
            guard io.saved() == false, eligible(io.machine, disabled: false), io.makeClaim() else {
                skip = 4
                return
            }
            pendingSleep = false
            let written = io.setDisabled(true)
            let saved = io.saved()
            if written, saved == true, eligible(readAfterWrite(true), disabled: true) {
                state = .holding
            } else {
                release()
                if state == .idle && !pendingSleep { skip = 4 }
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
            pendingSleep = false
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
            pendingSleep = pendingSleep || current.sleepDisabled == true
            // A failed command can still change one or both settings.
            _ = io.setDisabled(false)
            guard io.saved() == false else { return false }
            current = readAfterWrite(false)
            guard current.sleepDisabled == false else { return false }
        }
        guard io.removeClaim() else { return false }
        state = .idle
        // A stale claim at launch may have just been cleared on AC.
        idleSeconds = io.automatic ? 1 : 300
        skip = 0
        checkPendingSleep(current, justReleased: true)
        return true
    }

    private func checkPendingSleep(_ current: Machine, justReleased: Bool) {
        guard pendingSleep else { return }
        pendingSleep = false
        guard current.lidClosed == true, current.sleepDisabled == false else { return }
        if current.source != .battery {
            // Heat can release the override on AC before the same closed Mac is unplugged.
            pendingSleep = io.automatic
            return
        }
        guard justReleased || (io.saved() == false && io.automatic) else { return }
        let fresh = io.machine
        if fresh.closedOnBattery, fresh.sleepDisabled == false { io.sleepNow() }
    }
}
