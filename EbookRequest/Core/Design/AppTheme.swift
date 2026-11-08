import SwiftUI

/// Dashboard theme (Helmarr-inspired). The accent, background gradient, text tone, and
/// light/dark/system appearance are all user-selectable (see `ThemeManager`,
/// `AppThemeOption`, `AppColorSchemeOption`) — these static properties resolve against
/// `ThemeManager.shared.isDark` so every existing call site (`AppTheme.brand`,
/// `AppTheme.textPrimary`, …) keeps working unchanged and stays correct in both
/// appearances. Status colors stay fixed across themes since they carry meaning
/// (success/warning/error), not brand or appearance.
@MainActor
enum AppTheme {
    fileprivate static var isDark: Bool { ThemeManager.shared.isDark }
    private static var theme: AppThemeOption { ThemeManager.shared.current }

    static var brand: Color { theme.brand }
    static var brandDim: Color { brand.opacity(0.35) }

    static var backgroundTop: Color { isDark ? theme.backgroundTop : theme.lightBackgroundTop }
    static var backgroundMid: Color { isDark ? theme.backgroundMid : theme.lightBackgroundMid }
    static var backgroundBottom: Color { isDark ? theme.backgroundBottom : theme.lightBackgroundBottom }

    static var cardFill: Color { brand.opacity(isDark ? 0.16 : 0.09) }
    static var cardBorder: Color { isDark ? Color.white.opacity(0.14) : Color.black.opacity(0.08) }
    static var pillFill: Color { brand.opacity(isDark ? 0.14 : 0.08) }

    /// The dark-mode text tone picker (Blanc/Blanc chaud/Blanc froid) only makes sense
    /// against a dark background — light mode always uses a fixed near-black tone instead.
    static var textPrimary: Color { isDark ? ThemeManager.shared.textTone.primary : Color(red: 0.11, green: 0.11, blue: 0.13) }
    static var textSecondary: Color { textPrimary.opacity(isDark ? 0.62 : 0.6) }
    static var textTertiary: Color { textPrimary.opacity(isDark ? 0.4 : 0.38) }

    /// Translucent backing for cover/avatar placeholders — dark scrim in dark mode,
    /// light-gray scrim in light mode.
    static var imagePlaceholderFill: Color { isDark ? Color.black.opacity(0.3) : Color.black.opacity(0.08) }

    static let statusGreen = Color(red: 52 / 255, green: 199 / 255, blue: 89 / 255)
    static let statusOrange = Color(red: 255 / 255, green: 159 / 255, blue: 10 / 255)
    static let statusRed = Color(red: 255 / 255, green: 69 / 255, blue: 58 / 255)
    static let statusBlue = Color(red: 10 / 255, green: 132 / 255, blue: 255 / 255)

    static var backgroundGradient: LinearGradient {
        LinearGradient(colors: [backgroundTop, backgroundMid, backgroundBottom], startPoint: .top, endPoint: .bottom)
    }
}

/// Full-bleed gradient background with a soft brand-colored glow at the top, matching the
/// reference dashboard's look in both light and dark appearance.
struct DashboardBackground: View {
    var body: some View {
        ZStack {
            AppTheme.backgroundGradient
            RadialGradient(
                colors: [AppTheme.brand.opacity(AppTheme.isDark ? 0.28 : 0.16), .clear],
                center: .top, startRadius: 0, endRadius: 420
            )
            if ThemeManager.shared.current.id == "noel" {
                SnowflakeDecoration()
            }
        }
        .ignoresSafeArea()
    }
}

/// A handful of faint snowflakes baked into the gradient background itself — the only
/// decorative touch the Noël theme adds beyond its accent color and Home Screen icon. Part of
/// `DashboardBackground`, so it stays put like the gradient and the glow above it. Pinned via
/// per-corner `alignment` + a fixed pixel `offset` rather than a `GeometryReader` fraction of
/// the container's size: that size isn't actually constant here (it reflows as a collapsible
/// large-title nav bar changes height while scrolling), so the fractional positions were
/// silently recomputing mid-scroll — reading as the flakes "following" the scroll instead of
/// sitting still on the background. A fixed offset from a screen edge has nothing to recompute.
private struct SnowflakeDecoration: View {
    private let flakes: [(alignment: Alignment, dx: CGFloat, dy: CGFloat, size: CGFloat, opacity: Double)] = [
        (.topLeading, 50, 90, 16, 0.18),
        (.topTrailing, -60, 50, 20, 0.14),
        (.topTrailing, -40, 220, 13, 0.16),
        (.topLeading, 30, 300, 12, 0.12),
        (.topTrailing, -100, 140, 11, 0.15),
    ]

    var body: some View {
        ZStack {
            ForEach(Array(flakes.enumerated()), id: \.offset) { _, flake in
                Color.clear.overlay(alignment: flake.alignment) {
                    Image(systemName: "snowflake")
                        .font(.system(size: flake.size))
                        .foregroundStyle(.white.opacity(flake.opacity))
                        .offset(x: flake.dx, y: flake.dy)
                }
            }
        }
    }
}
