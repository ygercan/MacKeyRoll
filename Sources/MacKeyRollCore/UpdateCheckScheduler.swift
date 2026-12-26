import Foundation

/// Determines when an opt-in automatic update check should fire (weekly interval).
public enum UpdateCheckScheduler {
    public static let weeklyInterval: TimeInterval = 7 * 24 * 60 * 60

    public static func shouldRunAutomaticCheck(
        isEnabled: Bool,
        lastCheckedAt: Date?,
        now: Date = Date(),
        minimumInterval: TimeInterval = weeklyInterval
    ) -> Bool {
        guard isEnabled else { return false }
        guard let lastCheckedAt else { return true }
        return now.timeIntervalSince(lastCheckedAt) >= minimumInterval
    }
}
