import Foundation

struct UserStats: Decodable, Equatable, Sendable {
    let total: Int
    let pending: Int
    let completed: Int
    let canceled: Int
    let reported: Int
    let downloaded: Int
    let completionRate: Int
    let calibreSynced: Int
    let calibreFailed: Int
    let hardcoverSynced: Int
    let hardcoverFailed: Int

    /// Percentage of attempted syncs that succeeded, or `nil` if none were ever attempted.
    private static func syncRate(synced: Int, failed: Int) -> Int? {
        let attempted = synced + failed
        guard attempted > 0 else { return nil }
        return Int((Double(synced) / Double(attempted) * 100).rounded())
    }

    var calibreSyncRate: Int? { Self.syncRate(synced: calibreSynced, failed: calibreFailed) }
    var hardcoverSyncRate: Int? { Self.syncRate(synced: hardcoverSynced, failed: hardcoverFailed) }
}
