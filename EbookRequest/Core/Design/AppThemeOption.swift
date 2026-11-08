import SwiftUI
import UIKit

/// One selectable accent theme: a brand color, its matching dark *and* light background
/// gradients, and the Home Screen alternate icon that goes with it (`nil` for the default
/// icon already shipped in the asset catalog).
struct AppThemeOption: Identifiable, Equatable {
    let id: String
    let name: String
    let brand: Color
    let backgroundTop: Color
    let backgroundMid: Color
    let backgroundBottom: Color
    /// Matches the `CFBundleAlternateIcons` key in Info.plist; `nil` selects the primary icon.
    let alternateIconName: String?

    /// Light-mode backgrounds aren't hand-picked per theme — they're derived from the same
    /// brand hue as the dark ones (very light, barely saturated) so switching accent still
    /// re-tints the background consistently in both appearances.
    var lightBackgroundTop: Color { Color(hue: brand.hueComponent, saturation: 0.10, brightness: 0.99) }
    var lightBackgroundMid: Color { Color(hue: brand.hueComponent, saturation: 0.06, brightness: 0.965) }
    var lightBackgroundBottom: Color { Color(hue: brand.hueComponent, saturation: 0.05, brightness: 0.93) }

    static let violet = AppThemeOption(
        id: "violet",
        name: "Violet",
        brand: Color(red: 99 / 255, green: 102 / 255, blue: 241 / 255),
        backgroundTop: Color(red: 36 / 255, green: 24 / 255, blue: 58 / 255),
        backgroundMid: Color(red: 20 / 255, green: 14 / 255, blue: 34 / 255),
        backgroundBottom: Color(red: 10 / 255, green: 8 / 255, blue: 16 / 255),
        alternateIconName: nil
    )

    static let ocean = AppThemeOption(
        id: "ocean",
        name: "Océan",
        brand: Color(red: 59 / 255, green: 130 / 255, blue: 246 / 255),
        backgroundTop: Color(red: 16 / 255, green: 30 / 255, blue: 58 / 255),
        backgroundMid: Color(red: 10 / 255, green: 18 / 255, blue: 34 / 255),
        backgroundBottom: Color(red: 6 / 255, green: 10 / 255, blue: 18 / 255),
        alternateIconName: "AppIcon-Ocean"
    )

    static let emerald = AppThemeOption(
        id: "emerald",
        name: "Émeraude",
        brand: Color(red: 16 / 255, green: 185 / 255, blue: 129 / 255),
        backgroundTop: Color(red: 10 / 255, green: 40 / 255, blue: 32 / 255),
        backgroundMid: Color(red: 8 / 255, green: 24 / 255, blue: 20 / 255),
        backgroundBottom: Color(red: 6 / 255, green: 13 / 255, blue: 11 / 255),
        alternateIconName: "AppIcon-Emerald"
    )

    static let amber = AppThemeOption(
        id: "amber",
        name: "Ambre",
        brand: Color(red: 245 / 255, green: 158 / 255, blue: 11 / 255),
        backgroundTop: Color(red: 48 / 255, green: 30 / 255, blue: 10 / 255),
        backgroundMid: Color(red: 28 / 255, green: 18 / 255, blue: 8 / 255),
        backgroundBottom: Color(red: 14 / 255, green: 10 / 255, blue: 6 / 255),
        alternateIconName: "AppIcon-Amber"
    )

    static let rose = AppThemeOption(
        id: "rose",
        name: "Rose",
        brand: Color(red: 236 / 255, green: 72 / 255, blue: 153 / 255),
        backgroundTop: Color(red: 48 / 255, green: 16 / 255, blue: 36 / 255),
        backgroundMid: Color(red: 28 / 255, green: 10 / 255, blue: 22 / 255),
        backgroundBottom: Color(red: 14 / 255, green: 8 / 255, blue: 12 / 255),
        alternateIconName: "AppIcon-Rose"
    )

    static let graphite = AppThemeOption(
        id: "graphite",
        name: "Graphite",
        brand: Color(red: 142 / 255, green: 142 / 255, blue: 150 / 255),
        backgroundTop: Color(red: 32 / 255, green: 32 / 255, blue: 36 / 255),
        backgroundMid: Color(red: 20 / 255, green: 20 / 255, blue: 22 / 255),
        backgroundBottom: Color(red: 10 / 255, green: 10 / 255, blue: 11 / 255),
        alternateIconName: "AppIcon-Graphite"
    )

    // Red accent (buttons, highlights — stays legible and consistent with the other themes),
    // but the background gradient itself goes red at the top to pine green at the bottom, so
    // the theme reads as "Noël" (red + green) rather than plain red everywhere.
    static let noel = AppThemeOption(
        id: "noel",
        name: "Noël",
        brand: Color(red: 200 / 255, green: 16 / 255, blue: 46 / 255),
        backgroundTop: Color(red: 46 / 255, green: 10 / 255, blue: 16 / 255),
        backgroundMid: Color(red: 20 / 255, green: 24 / 255, blue: 18 / 255),
        backgroundBottom: Color(red: 8 / 255, green: 34 / 255, blue: 22 / 255),
        alternateIconName: "AppIcon-Noel"
    )

    static let all: [AppThemeOption] = [.violet, .ocean, .emerald, .amber, .rose, .graphite, .noel]
}

/// One selectable text tone — kept light enough to stay readable on every background above.
struct AppTextTone: Identifiable, Equatable {
    let id: String
    let name: String
    let primary: Color

    static let white = AppTextTone(id: "white", name: "Blanc", primary: .white)
    static let warm = AppTextTone(id: "warm", name: "Blanc chaud", primary: Color(red: 255 / 255, green: 248 / 255, blue: 231 / 255))
    static let cool = AppTextTone(id: "cool", name: "Blanc froid", primary: Color(red: 226 / 255, green: 232 / 255, blue: 255 / 255))

    static let all: [AppTextTone] = [.white, .warm, .cool]
}

/// Whether the app follows the system's light/dark setting or is pinned to one.
struct AppColorSchemeOption: Identifiable, Equatable {
    let id: String
    let name: String
    let symbolName: String
    /// `nil` for `.system` — tells SwiftUI's `.preferredColorScheme` to defer to the OS.
    let resolvedScheme: ColorScheme?

    static let system = AppColorSchemeOption(id: "system", name: "Système", symbolName: "circle.lefthalf.filled", resolvedScheme: nil)
    static let light = AppColorSchemeOption(id: "light", name: "Clair", symbolName: "sun.max.fill", resolvedScheme: .light)
    static let dark = AppColorSchemeOption(id: "dark", name: "Sombre", symbolName: "moon.fill", resolvedScheme: .dark)

    static let all: [AppColorSchemeOption] = [.system, .light, .dark]
}

extension Color {
    /// Hue in `Color(hue:saturation:brightness:)`'s 0...1 space, extracted via `UIColor`.
    var hueComponent: Double {
        var hue: CGFloat = 0, saturation: CGFloat = 0, brightness: CGFloat = 0, alpha: CGFloat = 0
        UIColor(self).getHue(&hue, saturation: &saturation, brightness: &brightness, alpha: &alpha)
        return Double(hue)
    }
}
