import Foundation

/// Cancel flag and progress throttle shared with the mover's off-main progress callback.
final class ExternalDriveRunControl: @unchecked Sendable {
    private static let reportInterval: TimeInterval = 0.1
    private let lock = NSLock()
    private var cancelled = false
    private var lastReport = Date.distantPast

    var isCancelled: Bool { lock.withLock { cancelled } }

    func cancel() { lock.withLock { cancelled = true } }

    /// True at most ~10 times a second, so huge files don't flood the main actor.
    func shouldReport(now: Date = Date()) -> Bool {
        lock.withLock {
            guard now.timeIntervalSince(lastReport) >= Self.reportInterval else { return false }
            lastReport = now
            return true
        }
    }
}
