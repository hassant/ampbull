import Darwin
import Foundation
import IOKit.ps
import notify

struct MacPower: PowerIO {
    var automatic: Bool { Mode.automatic }
    var machine: Machine { Machine.read() }

    var claim: PowerClaim {
        guard Mode.directoryOwner(Mode.base) == 0 else { return .invalid }
        var info = stat()
        guard lstat(Mode.claim, &info) == 0 else { return errno == ENOENT ? .missing : .invalid }
        guard info.st_mode & S_IFMT == S_IFDIR, info.st_uid == 0, info.st_mode & 0o7777 == 0o700,
              (try? FileManager.default.contentsOfDirectory(atPath: Mode.claim))?.isEmpty == true
        else { return .invalid }
        return .owned
    }

    func makeClaim() -> Bool {
        claim == .missing && mkdir(Mode.claim, 0o700) == 0 && claim == .owned
    }

    func removeClaim() -> Bool { claim == .owned && rmdir(Mode.claim) == 0 }
    func saved() -> Bool? { run(["-g"]).flatMap(savedSleepDisabled) }
    func setDisabled(_ disabled: Bool) -> Bool {
        run(["-a", "disablesleep", disabled ? "1" : "0"]) != nil
    }
    func sleepNow() { _ = run(["sleepnow"]) }

    private func run(_ arguments: [String]) -> String? {
        let task = Process()
        let pipe = Pipe()
        let done = DispatchSemaphore(value: 0)
        task.executableURL = URL(fileURLWithPath: "/usr/bin/pmset")
        task.arguments = arguments
        task.environment = ["LC_ALL": "C"]
        task.standardInput = FileHandle.nullDevice
        task.standardError = FileHandle.nullDevice
        task.standardOutput = pipe
        // Foundation reaps the child before reporting its termination.
        task.terminationHandler = { _ in done.signal() }
        do { try task.run() } catch { return nil }
        guard done.wait(timeout: .now() + 2) == .success else {
            if task.isRunning { task.terminate() }
            if done.wait(timeout: .now() + .milliseconds(150)) == .timedOut, task.isRunning {
                _ = kill(task.processIdentifier, SIGKILL)
                _ = done.wait(timeout: .now() + .milliseconds(500))
            }
            return nil
        }
        let reader = pipe.fileHandleForReading
        guard task.terminationReason == .exit, task.terminationStatus == 0,
              fcntl(reader.fileDescriptor, F_SETFL, O_NONBLOCK) == 0 else { return nil }
        do { return String(data: try reader.readToEnd() ?? Data(), encoding: .utf8) }
        catch { return nil }
    }
}

// Watch the supplying source, not every battery percentage or time-remaining update.
final class PowerEvents {
    private let wake = DispatchSemaphore(value: 0)
    private let watchdog = DispatchSource.makeTimerSource(queue: .global(qos: .utility))
    private var token: Int32 = -1
    private var wakeToken: Int32 = -1
    private let thermalObserver: NSObjectProtocol
    private var directory: DispatchSourceFileSystemObject?
    private let hasPowerEvents: Bool
    var ready: Bool { hasPowerEvents && directory != nil }

    init(control: String, wakeHint: String = Mode.wakeHint) {
        let signal = wake
        thermalObserver = Machine.observeThermal(on: nil) { signal.signal() }
        watchdog.setEventHandler { signal.signal() }
        watchdog.resume()
        hasPowerEvents = notify_register_dispatch(kIOPSNotifyPowerSource, &token, .global()) { _ in
            signal.signal()
        } == NOTIFY_STATUS_OK
        // A wake hint carries no authority. Re-read the opt-in and sensors, just as on a timer tick.
        let status = notify_register_dispatch(wakeHint, &wakeToken, .global()) { _ in signal.signal() }
        if status != NOTIFY_STATUS_OK { wakeToken = -1 }

        let fd = open(control, O_EVTONLY | O_NOFOLLOW | O_DIRECTORY | O_CLOEXEC)
        guard fd >= 0 else { return }
        let source = DispatchSource.makeFileSystemObjectSource(
            fileDescriptor: fd, eventMask: [.write, .attrib, .rename, .delete, .revoke], queue: .global()
        )
        source.setEventHandler { signal.signal() }
        source.setCancelHandler { close(fd) }
        source.resume()
        directory = source
    }

    func interrupt() { wake.signal() }

    func wait(seconds: Int) {
        if !ready || seconds <= 1 {
            _ = wake.wait(timeout: .now() + .seconds(1))
            return
        }
        // Allow macOS to combine fallback wakes; actual power and mode events wake us directly.
        watchdog.schedule(deadline: .now() + .seconds(seconds), leeway: .milliseconds(seconds * 100))
        wake.wait()
        watchdog.schedule(deadline: .distantFuture)
    }

    deinit {
        watchdog.cancel()
        NotificationCenter.default.removeObserver(thermalObserver)
        if hasPowerEvents { notify_cancel(token) }
        if wakeToken >= 0 { notify_cancel(wakeToken) }
        directory?.cancel()
    }
}

#if !TESTING
@main
enum AmpBullService {
    static func main() {
        let args = CommandLine.arguments.dropFirst()
        guard args.isEmpty || args.elementsEqual(["--release"]) else { exit(64) }
        guard getuid() == 0, geteuid() == 0 else { exit(77) }
        let service = PowerService(MacPower())
        let events = PowerEvents(control: Mode.control)
        let stop = DispatchSemaphore(value: 0)
        let signals = [SIGTERM, SIGINT].map { number -> DispatchSourceSignal in
            _ = Darwin.signal(number, SIG_IGN)
            let source = DispatchSource.makeSignalSource(signal: number, queue: .global())
            source.setEventHandler { stop.signal(); events.interrupt() }
            source.resume()
            return source
        }
        let restored = withExtendedLifetime(signals) { () -> Bool in
            if args.isEmpty {
                while stop.wait(timeout: .now()) == .timedOut {
                    autoreleasepool { service.tick() }
                    events.wait(seconds: service.fallbackSeconds)
                }
            }
            for attempt in 0..<3 {
                if attempt > 0 { Thread.sleep(forTimeInterval: 0.2) }
                if service.release() { return true }
            }
            return false
        }
        exit(restored ? EXIT_SUCCESS : EXIT_FAILURE)
    }
}
#endif
