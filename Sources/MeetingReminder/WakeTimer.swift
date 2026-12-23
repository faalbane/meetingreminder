import Foundation

/// Calls back once after some time. It counts the time the Mac is asleep, and it fires while a menu
/// is open.
@MainActor
final class WakeTimer {
    private var timer: DispatchSourceTimer?

    /// - Parameter leeway: how much later it may be, to save power. Zero is for a bell: then macOS does
    ///   not put it off either when it slows down an app without windows.
    func schedule(after seconds: TimeInterval, leeway: TimeInterval, _ run: @escaping @MainActor () -> Void) {
        cancel()
        let timer = DispatchSource.makeTimerSource(flags: leeway == 0 ? .strict : [], queue: .main)
        timer.schedule(wallDeadline: .now() + max(seconds, 0), leeway: .milliseconds(Int(leeway * 1000)))
        timer.setEventHandler { MainActor.assumeIsolated(run) }
        timer.resume()
        self.timer = timer
    }

    func cancel() {
        timer?.cancel()
        timer = nil
    }
}
