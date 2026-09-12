import Foundation

enum RequestFormat: String, Codable, CaseIterable, Identifiable, Hashable, Sendable {
    case epub
    case pdf
    case mobi
    case azw3
    case fb2
    case cbz
    case cbr
    case unspecified = ""

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .unspecified: return "Peu importe"
        default: return rawValue.uppercased()
        }
    }
}

enum RequestCategory: String, Codable, CaseIterable, Identifiable, Hashable, Sendable {
    case ebook
    case comic
    case manga
    case unspecified = ""

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .ebook: return "Livre numérique"
        case .comic: return "Comic"
        case .manga: return "Manga"
        case .unspecified: return "Non spécifié"
        }
    }
}
