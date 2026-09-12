import Foundation

enum AppSection: String, Identifiable, CaseIterable, Hashable {
    case requests
    case newRequest
    case readingLibrary
    case notifications
    case recommendations
    case profile
    case admin

    var id: String { rawValue }

    var title: String {
        switch self {
        case .requests: return "Mes demandes"
        case .newRequest: return "Nouvelle demande"
        case .readingLibrary: return "Bibliothèque"
        case .notifications: return "Notifications"
        case .recommendations: return "Recommandations"
        case .profile: return "Profil"
        case .admin: return "Administration"
        }
    }

    /// Short label for the compact tab bar, where the Liquid Glass selection pill
    /// clips or overlaps its neighbor if the text is too long (unlike the sidebar,
    /// which has room for the full `title`).
    var tabTitle: String {
        switch self {
        case .requests: return "Demandes"
        case .admin: return "Admin"
        default: return title
        }
    }

    var symbolName: String {
        switch self {
        case .requests: return "list.bullet.rectangle"
        case .newRequest: return "plus.circle"
        case .readingLibrary: return "books.vertical"
        case .notifications: return "bell"
        case .recommendations: return "sparkles"
        case .profile: return "person.crop.circle"
        case .admin: return "shield.lefthalf.filled"
        }
    }

    /// Core sections declared first in the tab bar so they're never pushed into the
    /// system "More" overflow — see `RootView` for why declaration order matters here.
    static var tabSections: [AppSection] {
        [.requests, .readingLibrary, .notifications, .profile]
    }
}
