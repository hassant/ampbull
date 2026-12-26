import Foundation
import notify

private final class Simulation: PowerIO {
    var claim = PowerClaim.missing
    var automatic = true
    var source = PowerSource.ac
    var lid: Bool? = false
    var live: Bool? = false
    var stored: Bool? = false
    var thermal = ProcessInfo.ThermalState.nominal
    var canCreate = true
    var canRemove = true
    var reads = 0
    var writes: [Bool] = []
    var sleeps = 0
    var onRead: ((Simulation) -> Void)?
    var onWrite: ((Simulation, Bool) -> Bool)?
    var onRemove: ((Simulation) -> Void)?
    var onSample: ((Simulation) -> Void)?
    var machine: Machine {
        onSample?(self)
        return Machine(source: source, lidClosed: lid, sleepDisabled: live, thermal: thermal)
    }

    func makeClaim() -> Bool {
        precondition(claim == .missing && live == false && stored == false)
        guard canCreate else { return false }
        claim = .owned
        return true
    }
    func removeClaim() -> Bool {
        precondition(claim == .owned && live == false && stored == false)
        guard canRemove else { return false }
        claim = .missing
        onRemove?(self)
        return true
    }
    func saved() -> Bool? {
        reads += 1
        onRead?(self)
        return stored
    }
    func setDisabled(_ disabled: Bool) -> Bool {
        precondition(claim == .owned)
        writes.append(disabled)
        live = disabled
        stored = disabled
        return onWrite?(self, disabled) ?? true
    }
    func sleepNow() {
        precondition(claim == .missing && source == .battery && lid == true && live == false)
        sleeps += 1
    }
}

@main
enum PowerTests {
    static func main() {
        var passed = 0
        func test(_ name: String, _ body: (Simulation, PowerService) -> Void) {
            let io = Simulation()
            body(io, PowerService(io))
            passed += 1
            print("PASS \(name)")
        }
        test("saved-settings") { _, _ in
            let headers = "System-wide power settings:\nCurrently in use:\n"
            precondition(savedSleepDisabled(headers + " sleep 10") == false)
            precondition(savedSleepDisabled(headers + " SleepDisabled\t0") == false)
            precondition(savedSleepDisabled("System-wide power settings:\n SleepDisabled 1\nCurrently in use:") == true)
            precondition(savedSleepDisabled("SleepDisabled 0") == nil)
            for row in ["SleepDisabled", "SleepDisabled=0", "SleepDisabled 2", "SleepDisabled 1 x",
                        "SleepDisabled 0\nSleepDisabled 0", "sleepdisabled 1"] {
                precondition(savedSleepDisabled(headers + row) == nil)
            }
        }
        test("native-read-only-pmset") { _, _ in
            precondition(MacPower().saved() != nil)
        }
        for heat in [ProcessInfo.ThermalState.serious, .critical] {
            test("heat-guard-\(heat.rawValue)") { io, service in
                io.thermal = heat
                service.tick()
                precondition(io.claim == .missing && io.reads == 0 && io.writes.isEmpty)
                io.thermal = .fair
                service.tick()
                precondition(io.claim == .owned && io.writes == [true])
                io.lid = true
                io.thermal = heat
                for _ in 0..<5 { service.tick() }
                precondition(io.automatic && io.claim == .missing && io.writes == [true, false])
                precondition(io.live == false && io.stored == false && io.sleeps == 0)
                io.source = .battery
                for _ in 0..<3 { service.tick() }
                guard io.sleeps == 1 else {
                    print("FAIL closed-lid unplug after thermal release: \(io.sleeps) sleep requests")
                    exit(1)
                }
                precondition(io.claim == .missing && io.writes == [true, false])
                io.source = .ac
                io.thermal = .nominal
                service.tick()
                precondition(io.claim == .owned && io.writes == [true, false, true])
            }
        }
        func releaseForHeat(_ io: Simulation, _ service: PowerService) {
            service.tick()
            io.lid = true
            io.thermal = .critical
            service.tick()
            precondition(io.claim == .missing && io.writes == [true, false] && io.sleeps == 0)
        }
        test("deferred-sleep-recovery") { _, _ in
            let interruptions: [(String, (Simulation) -> Void)] = [
                ("failed saved read", { $0.stored = nil }),
                ("second unplug after reconnect during saved read", { $0.onRead = { $0.source = .ac } }),
                ("unknown power", { $0.onRead = { $0.source = .unknown } }),
                ("unknown lid", { $0.lid = nil }), ("unknown live switch", { $0.live = nil })
            ]
            var failures: [String] = []
            for (name, interrupt) in interruptions {
                let io = Simulation()
                let service = PowerService(io)
                releaseForHeat(io, service)
                io.source = .battery
                interrupt(io)
                service.tick()
                io.onRead = nil
                let interruptedReads = io.reads
                for _ in 0..<3 { service.tick() }
                precondition(io.sleeps == 0 && io.writes == [true, false])
                if io.source == .ac { precondition(io.reads == interruptedReads) }
                io.source = .battery
                io.lid = true
                io.live = false
                io.stored = false
                let reads = io.reads
                for _ in 0..<5 { service.tick() }
                if io.sleeps != 1 || io.reads != reads + 1 {
                    failures.append("\(name) (\(io.sleeps) sleeps, \(io.reads - reads) reads)")
                }
                precondition(io.claim == .missing && io.writes == [true, false])
            }
            if !failures.isEmpty {
                print("FAIL deferred sleep after \(failures.joined(separator: ", "))")
                exit(1)
            }
        }
        test("bounded-deferred-sleep-retries") { io, service in
            releaseForHeat(io, service)
            io.source = .battery
            io.stored = nil
            for _ in 0..<3 {
                service.tick()
                precondition(service.fallbackSeconds == 1)
            }
            for _ in 0..<5 {
                service.tick()
                precondition(service.fallbackSeconds == 60 && io.sleeps == 0)
            }
            io.stored = false
            service.tick()
            precondition(io.sleeps == 1 && io.writes == [true, false] && service.fallbackSeconds == 60)
        }
        let cancellations: [(Simulation) -> Void] = [
            { $0.lid = false }, { $0.automatic = false }, { $0.live = true }, { $0.stored = true }
        ]
        test("cancel-sleep-after-thermal-release") { _, _ in
            for change in cancellations {
                let io = Simulation()
                let service = PowerService(io)
                releaseForHeat(io, service)
                change(io)
                service.tick()
                io.lid = true
                io.source = .battery
                service.tick()
                precondition(io.sleeps == 0 && io.writes == [true, false])
            }
        }
        test("cancel-sleep-during-or-after-failed-read") { _, _ in
            for change in cancellations {
                for duringRead in [true, false] {
                    let io = Simulation()
                    let service = PowerService(io)
                    releaseForHeat(io, service)
                    io.source = .battery
                    io.stored = nil
                    if duringRead { io.onRead = change }
                    service.tick()
                    io.onRead = nil
                    if !duringRead {
                        change(io)
                        service.tick()
                    }
                    let reads = io.reads
                    io.lid = true
                    io.automatic = true
                    io.live = false
                    io.stored = false
                    for _ in 0..<5 { service.tick() }
                    precondition(io.sleeps == 0 && io.reads == reads && io.writes == [true, false])
                }
            }
        }
        test("cancel-sleep-on-saved-override-while-cooling") { io, service in
            releaseForHeat(io, service)
            io.thermal = .nominal
            io.stored = true
            service.tick()
            io.stored = false
            io.source = .battery
            for _ in 0..<8 { service.tick() }
            precondition(io.sleeps == 0 && io.claim == .missing && io.writes == [true, false])
        }
        test("heat-during-enable") { io, service in
            io.onWrite = { power, enabling in
                if enabling { power.live = false; power.thermal = .critical }
                return true
            }
            service.tick()
            precondition(io.writes == [true, false] && io.claim == .missing && io.sleeps == 0)
        }
        test("hot-restart-respects-ownership") { io, service in
            io.live = true
            io.stored = true
            io.thermal = .serious
            service.tick()
            precondition(io.writes.isEmpty && io.claim == .missing)
            io.claim = .owned
            PowerService(io).tick()
            precondition(io.claim == .missing && io.writes == [false])
        }
        test("control-events") { _, _ in
            let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
            try! FileManager.default.createDirectory(at: dir, withIntermediateDirectories: false)
            defer { try? FileManager.default.removeItem(at: dir) }
            let wakeHint = "self.ampbull.test.\(UUID().uuidString)"
            let events = PowerEvents(control: dir.path, wakeHint: wakeHint)
            precondition(events.ready)
            // The self. namespace keeps the wake test inside this process.
            let wakeDeadline = DispatchTime.now() + .seconds(1)
            precondition(notify_post(wakeHint) == NOTIFY_STATUS_OK)
            events.wait(seconds: 2)
            precondition(DispatchTime.now() < wakeDeadline)
            let flag = dir.appendingPathComponent("automatic")
            try! FileManager.default.createDirectory(at: flag, withIntermediateDirectories: false)
            let firstDeadline = DispatchTime.now() + .seconds(1)
            events.wait(seconds: 2)
            precondition(DispatchTime.now() < firstDeadline)
            try! FileManager.default.removeItem(at: flag)
            let secondDeadline = DispatchTime.now() + .seconds(1)
            events.wait(seconds: 2)
            precondition(DispatchTime.now() < secondDeadline)
            // This notification is local to the test process. It does not change system temperature.
            NotificationCenter.default.post(name: ProcessInfo.thermalStateDidChangeNotification,
                                            object: ProcessInfo.processInfo)
            let thermalDeadline = DispatchTime.now() + .seconds(1)
            events.wait(seconds: 2)
            precondition(DispatchTime.now() < thermalDeadline)
            precondition(!PowerEvents(control: flag.path).ready)
        }
        test("watchdog-cadence") { io, service in
            io.source = .battery
            service.tick()
            precondition(service.fallbackSeconds == 60)
            io.source = .ac
            service.tick()
            precondition(service.fallbackSeconds == 5)
            io.canRemove = false
            io.automatic = false
            service.tick()
            precondition(service.fallbackSeconds == 1)
            io.canRemove = true
            service.tick()
            service.tick()
            precondition(service.fallbackSeconds == 300)
        }
        test("AC-hold") { io, service in
            service.tick()
            io.lid = true
            for _ in 0..<60 { service.tick() }
            precondition(io.writes == [true] && io.claim == .owned && io.reads == 2)
        }
        test("off-and-battery-stay-quiet") { io, service in
            io.automatic = false
            io.onSample = { _ in preconditionFailure("No hardware reads needed while off") }
            for _ in 0..<60 { service.tick() }
            io.onSample = nil
            io.automatic = true
            io.source = .battery
            for _ in 0..<60 { service.tick() }
            precondition(io.reads == 0 && io.writes.isEmpty && io.sleeps == 0)
        }
        test("battery") { io, service in
            service.tick()
            io.source = .battery
            io.lid = true
            for _ in 0..<10 { service.tick() }
            precondition(io.writes == [true, false] && io.sleeps == 1 && io.claim == .missing)
        }
        test("close-during-release") { io, service in
            service.tick()
            io.source = .battery
            io.onWrite = { power, enabled in
                if !enabled { power.lid = true }
                return true
            }
            service.tick()
            guard io.claim == .missing && io.sleeps == 1 else {
                print("FAIL close-during-release: sleep requests = \(io.sleeps)")
                exit(1)
            }
        }
        test("delayed-live-setting") { io, service in
            io.onWrite = { power, enabled in
                power.live = !enabled
                var samples = 0
                power.onSample = { power in
                    samples += 1
                    if samples == 3 { power.live = enabled; power.onSample = nil }
                }
                return true
            }
            service.tick()
            guard io.writes == [true] && io.claim == .owned && io.live == true else {
                print("FAIL delayed-live-setting: writes = \(io.writes)")
                exit(1)
            }
            io.source = .battery
            service.tick()
            precondition(io.writes == [true, false] && io.claim == .missing && io.live == false)
        }
        test("unplug-before-delayed-enable") { io, service in
            io.onWrite = { power, enabled in
                if enabled { power.live = false; power.source = .battery }
                return true
            }
            service.tick()
            precondition(io.writes == [true, false] && io.automatic)
            precondition(io.live == false && io.stored == false && io.claim == .missing)
        }
        test("open-lid") { io, service in
            service.tick()
            io.source = .battery
            service.tick()
            io.source = .ac
            service.tick()
            precondition(io.writes == [true, false, true] && io.sleeps == 0)
        }
        let losses: [(String, (Simulation) -> Void)] = [
            ("unknown-source", { $0.source = .unknown }), ("unknown-lid", { $0.lid = nil }),
            ("unknown-live", { $0.live = nil }), ("automatic-off", { $0.automatic = false })
        ]
        for (name, lose) in losses {
            test(name) { io, service in
                let cold = Simulation()
                lose(cold)
                PowerService(cold).tick()
                precondition(cold.claim == .missing && cold.reads == 0 && cold.writes.isEmpty)
                service.tick()
                lose(io)
                service.tick()
                precondition(io.writes == [true, false] && io.claim == .missing && io.sleeps == 0)
            }
        }
        test("foreign-or-unreadable") { _, _ in
            for (live, stored) in [(true, false as Bool?), (false, true), (false, nil)] {
                let io = Simulation()
                io.live = live
                io.stored = stored
                let service = PowerService(io)
                for _ in 0..<4 { service.tick() }
                precondition(service.release() && io.writes.isEmpty && io.claim == .missing && io.reads <= 1)
            }
        }
        test("claim-refused") { io, service in
            io.claim = .invalid
            service.tick()
            precondition(!service.release() && io.reads == 0)
            io.claim = .missing
            io.canCreate = false
            PowerService(io).tick()
            precondition(io.writes.isEmpty && io.claim == .missing)
        }
        test("restart-held") { io, service in
            io.claim = .owned
            io.live = true
            io.stored = true
            service.tick()
            service.tick()
            precondition(io.reads == 1 && io.writes.isEmpty && io.claim == .owned)
            io.source = .battery
            PowerService(io).tick()
            precondition(io.writes == [false] && io.claim == .missing)
        }
        test("stale-claim") { io, service in
            io.claim = .owned
            io.source = .battery
            io.lid = true
            service.tick()
            precondition(io.claim == .missing && io.writes.isEmpty && io.sleeps == 0)
            io.claim = .owned
            io.stored = true
            service.tick()
            precondition(io.writes == [false] && io.claim == .missing)
        }
        test("preflight-race") { io, service in
            io.onRead = { $0.live = true }
            service.tick()
            precondition(io.claim == .missing && io.writes.isEmpty)
        }
        test("unplug-during-enable") { io, service in
            io.onWrite = { power, _ in power.source = .battery; power.lid = true; return true }
            service.tick()
            precondition(io.writes == [true, false] && io.claim == .missing && io.sleeps == 1)
        }
        test("opt-out-while-enabling") { io, service in
            io.onWrite = { power, enabling in
                if enabling { power.automatic = false }
                return true
            }
            // Simulate the opt-out sent by Quit while the first system write is in progress.
            for _ in 0..<8 { service.tick() }
            precondition(io.writes == [true, false] && io.claim == .missing)
            precondition(io.stored == false && io.live == false && io.sleeps == 0)
        }
        let races: [(String, (Simulation) -> Void)] = [
            ("replug", { $0.source = .ac }), ("reopen", { $0.lid = false }),
            ("unknown-before-sleep", { $0.source = .unknown })
        ]
        for (name, change) in races {
            test(name) { io, service in
                service.tick()
                io.source = .battery
                io.lid = true
                io.onRemove = change
                service.tick()
                precondition(io.writes == [true, false] && io.claim == .missing && io.sleeps == 0)
            }
        }
        test("partial-write") { _, _ in
            for (live, stored, success) in [(true, false, true), (false, true, false), (true, true, false)] {
                let io = Simulation()
                io.onWrite = { power, enabled in
                    guard enabled else { return true }
                    power.live = live
                    power.stored = stored
                    return success
                }
                PowerService(io).tick()
                precondition(io.writes == [true, false] && io.claim == .missing)
            }
        }
        test("release-retry") { io, service in
            service.tick()
            io.source = .battery
            io.lid = true
            io.onWrite = { power, _ in power.live = true; return false }
            service.tick()
            precondition(io.claim == .owned && io.sleeps == 0)
            io.onWrite = nil
            for _ in 0..<3 { service.tick() }
            precondition(io.claim == .missing && io.writes == [true, false, false] && io.sleeps == 1)
        }
        test("replug-before-restoration-retry") { io, service in
            service.tick()
            io.source = .battery
            io.lid = true
            io.onWrite = { power, _ in power.stored = true; power.live = true; return false }
            service.tick()
            precondition(io.claim == .owned && io.writes == [true, false] && io.sleeps == 0)
            io.source = .ac
            io.onWrite = nil
            for _ in 0..<5 { service.tick() }
            precondition(io.writes == [true, false, false, true] && io.sleeps == 0)
            precondition(io.claim == .owned && io.live == true && io.stored == true)
        }
        test("second-launch-after-failed-startup-release") { io, service in
            service.tick()
            io.source = .battery
            io.lid = true
            io.onWrite = { power, _ in power.stored = true; power.live = true; return false }
            PowerService(io).tick()
            precondition(io.claim == .owned && io.sleeps == 0)
            io.onWrite = nil
            let nextLaunch = PowerService(io)
            for _ in 0..<3 { nextLaunch.tick() }
            precondition(io.writes == [true, false, false] && io.sleeps == 1)
            precondition(io.claim == .missing && io.live == false && io.stored == false)
        }
        test("unplug-retains-sleep-request-through-unreadable-settings") { io, service in
            service.tick()
            io.lid = true
            io.source = .battery
            io.onRead = { $0.stored = nil }
            for _ in 0..<3 { service.tick() }
            precondition(io.claim == .owned && io.sleeps == 0)
            io.onRead = nil
            io.stored = false
            for _ in 0..<3 { service.tick() }
            precondition(io.sleeps == 1 && io.claim == .missing)
        }
        test("readback-retry") { io, service in
            service.tick()
            io.automatic = false
            io.onRead = { $0.stored = nil }
            service.tick()
            precondition(io.claim == .owned)
            io.onRead = nil
            io.stored = false
            io.automatic = true
            service.tick()
            service.tick()
            precondition(io.claim == .missing && io.writes == [true, false])
        }
        test("quit-rollback") { io, service in
            service.tick()
            io.canRemove = false
            io.onWrite = { _, _ in false }
            precondition(!service.release() && io.claim == .owned)
            io.canRemove = true
            precondition(service.release() && service.release() && io.claim == .missing)
            precondition(io.writes == [true, false] && io.sleeps == 0)
        }
        print("\(passed) tests passed")
    }
}
