import SwiftUI

/// SF Symbol + accent per category/tier — the server doesn't send icons or colors (beyond the
/// fixed hex palette in the spec), so this mapping lives entirely on the client. Kept separate
/// from `AchievementCategory` (Core/Models, also compiled into the share extension target, which
/// has no access to `Core/Design`/`Color(hex:)`).
enum AchievementDisplay {
    static let genericAccent = Color(hex: "6366f1")

    static func color(for tier: AchievementCategory.Tier) -> Color {
        switch tier {
        case .bronze: Color(hex: "b8763b")
        case .silver: Color(hex: "a7b0bd")
        case .gold: Color(hex: "e6b93d")
        case .platinum: Color(hex: "5fd0d6")
        case .diamond: Color(hex: "9b8cf2")
        // Placeholder hex — pending backend/web confirmation, see the handoff prompt. Swap these
        // for the official values once given, to stay visually consistent with the web version.
        case .diamondBlue: Color(hex: "3b82f6")
        case .diamondRed: Color(hex: "ef4444")
        case .diamondBlack: Color(hex: "52525b")
        case .legend: Color(hex: "c026d3")
        }
    }

    static func label(for tier: AchievementCategory.Tier) -> String {
        switch tier {
        case .bronze: "Bronze"
        case .silver: "Argent"
        case .gold: "Or"
        case .platinum: "Platine"
        case .diamond: "Diamant"
        case .diamondBlue: "Diamant bleu"
        case .diamondRed: "Diamant rouge"
        case .diamondBlack: "Diamant noir"
        case .legend: "Légende"
        }
    }

    static func symbolName(for categoryId: String) -> String {
        switch categoryId {
        case "requests": return "tray.full.fill"
        case "reading": return "book.fill"
        case "chatbot": return "bubble.left.and.bubble.right.fill"
        case "aiBestseller": return "wand.and.stars"
        case "tenure": return "calendar"
        case "calibreSync": return "books.vertical.fill"
        case "hardcoverSync": return "book.closed.fill"
        case "twoFactor": return "lock.shield.fill"
        case "emailVerified": return "checkmark.seal.fill"
        case "connectors": return "puzzlepiece.extension.fill"
        case "kindle": return "envelope.fill"
        case "nightOwl": return "moon.stars.fill"
        case "iosConnected": return "iphone"
        case "iosAlpha": return "flask.fill"
        case "easterEgg": return "sparkles"
        case "found404": return "questionmark.folder.fill"
        case "readingShare": return "person.2.fill"
        case "activityVisited": return "chart.bar.fill"
        case "streak": return "flame.fill"
        default: return "trophy.fill"
        }
    }
}
