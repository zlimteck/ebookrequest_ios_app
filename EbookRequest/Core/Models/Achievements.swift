import Foundation

/// `GET /api/users/me/achievements` — a mix of progressive categories (`tiers` + `count`, e.g.
/// "Requêtes" bronze/silver/gold/…) and simple boolean ones (`unlocked` only, e.g. "2FA activée").
/// Both shapes decode into the same struct since every field but `id`/`label` is optional.
/// Pure data model, no SwiftUI — colors/icons for display live in `Features/Profile` instead,
/// since this file is also compiled into the share extension target (no `Core/Design` there).
struct AchievementCategory: Decodable, Identifiable, Sendable {
    /// `diamondBlue`/`diamondRed`/`diamondBlack`/`legend` are the ranks above `diamond`, for
    /// categories with more numeric thresholds than named ranks (e.g. 7 thresholds for requests/
    /// reading/sync, 8 for tenure) — raw values and colors pending backend/web confirmation.
    enum Tier: String, Decodable, Sendable, CaseIterable {
        case bronze, silver, gold, platinum, diamond
        case diamondBlue, diamondRed, diamondBlack, legend
    }

    struct TierProgress: Decodable, Identifiable, Sendable {
        let tier: Tier
        let threshold: Int
        let unlocked: Bool
        /// `tier` alone isn't unique: categories with more numeric thresholds than named ranks
        /// (e.g. 7 thresholds for only 5 tier names — bronze…diamond) repeat "diamond" past the
        /// top rank, and `ForEach` keying two entries on the same id visibly mixes up their
        /// rendered content (same label/threshold shown twice). `threshold` is always distinct.
        var id: String { "\(tier.rawValue)-\(threshold)" }
    }

    let id: String
    let label: String
    let count: Int?
    let unlocked: Bool?
    let tiers: [TierProgress]?
    let connectors: [String]?

    /// Booleans-only categories (`twoFactor`, `easterEgg`…) have no `tiers` — this is their single
    /// unlocked state, defaulting to locked if the server ever omits the field entirely.
    var isSimpleBoolean: Bool { tiers == nil }
    var isUnlockedBoolean: Bool { unlocked ?? false }

    /// Highest tier reached so far, for the medallion's ring color when there's no next tier to
    /// aim for yet (or none unlocked at all, in which case this is `nil` and the card renders locked).
    var highestUnlockedTier: Tier? {
        tiers?.filter(\.unlocked).map(\.tier).last
    }
}

struct AchievementsSummary: Decodable, Sendable {
    let unlocked: Int
    let total: Int
}

/// Consecutive-day activity streak (`src/services/streakService.js`) — `longest` is sticky,
/// `current` resets once a calendar day is skipped. Drives the "Série d'activité" category.
struct ActivityStreak: Decodable, Sendable {
    let current: Int
    let longest: Int
}

/// A found secret flag (mini-CTF, `src/routes/flags.js` — deliberately absent from API.md so
/// the routes stay something to stumble onto, not something documented). The server only ever
/// lists flags already in `User.unlockedFlags`: there's no "locked" entry, count, or hint for
/// ones not yet found, by design — mirror that here, never show anything beyond what's unlocked.
struct AchievementFlag: Decodable, Identifiable, Sendable {
    let slug: String
    let label: String
    var id: String { slug }
}

struct AchievementsResponse: Decodable, Sendable {
    let categories: [AchievementCategory]
    let summary: AchievementsSummary
    /// Purely derived server-side (highest tier reached across every progressive category) —
    /// `nil` until at least one tier is unlocked anywhere. Shown as a cosmetic title next to the
    /// username on the profile card, hideable via `User.showProfileTitle`.
    let topTier: AchievementCategory.Tier?
    let streak: ActivityStreak?
    let flags: [AchievementFlag]?
}
