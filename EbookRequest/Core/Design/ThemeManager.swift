import UIKit
import SwiftUI
import Observation
import WidgetKit

/// Persists and applies the selected accent theme, text tone, color scheme (system/light/
/// dark), and Home Screen icon. `AppTheme`'s static properties read from `ThemeManager.shared`
/// — since its stored properties are `@Observable`-tracked, any SwiftUI view whose `body`
/// reads `AppTheme.X` (even indirectly, through the enum's static computed properties) gets
/// automatically re-rendered when they change — no manual invalidation needed, and unlike a
/// root-level `.id()` rebuild, navigation state (open sheets, nav stacks, tab selection) is
/// preserved.
@MainActor
@Observable
final class ThemeManager {
    static let shared = ThemeManager()

    private(set) var current: AppThemeOption
    private(set) var textTone: AppTextTone
    private(set) var colorSchemeOption: AppColorSchemeOption
    /// The OS's live light/dark setting. Kept in sync two ways: live, while the app is in the
    /// foreground, by `SystemColorSchemeObserver` forwarding SwiftUI's own
    /// `@Environment(\.colorScheme)`; and resynced directly from `UITraitCollection` on every
    /// `UIApplication.didBecomeActiveNotification` (see `resyncSystemColorSchemeFromUIKit`),
    /// since the SwiftUI environment can still lag by a beat right at resume — e.g. after the
    /// OS flips appearance on an automatic schedule while the app was fully suspended.
    var systemColorScheme: ColorScheme = .dark

    /// The scheme actually in effect right now, resolving `.system` against `systemColorScheme`.
    var isDark: Bool {
        switch colorSchemeOption.resolvedScheme {
        case .dark: return true
        case .light: return false
        default: return systemColorScheme == .dark
        }
    }

    private static let themeDefaultsKey = "selectedThemeID"
    private static let textToneDefaultsKey = "selectedTextToneID"
    private static let colorSchemeDefaultsKey = "selectedColorSchemeID"

    private init() {
        let defaults = WidgetSharedStore.defaults
        let themeID = defaults.string(forKey: Self.themeDefaultsKey)
        current = AppThemeOption.all.first { $0.id == themeID } ?? .violet
        let toneID = defaults.string(forKey: Self.textToneDefaultsKey)
        textTone = AppTextTone.all.first { $0.id == toneID } ?? .white
        let schemeID = defaults.string(forKey: Self.colorSchemeDefaultsKey)
        colorSchemeOption = AppColorSchemeOption.all.first { $0.id == schemeID } ?? .dark

        // Belt-and-suspenders re-sync for `systemColorScheme`, independent of any SwiftUI
        // view's lifecycle: `SystemColorSchemeObserver`'s `.onChange(of: scenePhase)` reads
        // `@Environment(\.colorScheme)` at the moment the scene becomes active, but that
        // environment value can still lag one beat behind the real OS setting right then —
        // so a resume right after a long background stint (system flipped appearance while
        // fully suspended) could re-write the same stale value instead of correcting it.
        // Reading `UITraitCollection` directly from UIKit here has no such lag.
        NotificationCenter.default.addObserver(
            forName: UIApplication.didBecomeActiveNotification, object: nil, queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.resyncSystemColorSchemeFromUIKit()
            }
        }
    }

    private func resyncSystemColorSchemeFromUIKit() {
        // `UIScreen.main` is deprecated (iOS 26) in favor of a screen reached through a
        // specific view/window — go through the active window scene's key window instead,
        // falling back to its first window if none is marked key yet.
        let keyWindow = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .first { $0.activationState == .foregroundActive }?
            .windows.first { $0.isKeyWindow }
        // No window found (shouldn't happen right after `didBecomeActive`, but if it does,
        // leave `systemColorScheme` as-is rather than guessing wrong).
        guard let style = keyWindow?.traitCollection.userInterfaceStyle, style != .unspecified else { return }
        systemColorScheme = style == .dark ? .dark : .light
    }

    func select(theme: AppThemeOption) {
        guard theme.id != current.id else { return }
        current = theme
        WidgetSharedStore.defaults.set(theme.id, forKey: Self.themeDefaultsKey)
        applyAlternateIcon(theme.alternateIconName)
        // The widget reads this same key to match the app's accent color — nudge it to
        // redraw now rather than waiting for its next scheduled timeline refresh.
        WidgetCenter.shared.reloadAllTimelines()
    }

    func select(textTone: AppTextTone) {
        guard textTone.id != self.textTone.id else { return }
        self.textTone = textTone
        WidgetSharedStore.defaults.set(textTone.id, forKey: Self.textToneDefaultsKey)
    }

    func select(colorScheme: AppColorSchemeOption) {
        guard colorScheme.id != colorSchemeOption.id else { return }
        colorSchemeOption = colorScheme
        WidgetSharedStore.defaults.set(colorScheme.id, forKey: Self.colorSchemeDefaultsKey)
    }

    private func applyAlternateIcon(_ name: String?) {
        guard UIApplication.shared.supportsAlternateIcons else { return }
        guard UIApplication.shared.alternateIconName != name else { return }
        UIApplication.shared.setAlternateIconName(name) { error in
            if let error {
                print("Failed to set alternate icon: \(error.localizedDescription)")
            }
        }
    }
}

/// Invisible helper mounted once at the app root: SwiftUI resolves `@Environment(\.colorScheme)`
/// to the OS setting whenever nothing overrides it further up, and keeps it live-updated when
/// the user flips Settings > Display & Brightness — so this just forwards that into
/// `ThemeManager` for `AppTheme`'s static properties (which have no `View` context of their
/// own) to read.
struct SystemColorSchemeObserver: ViewModifier {
    @Environment(\.colorScheme) private var colorScheme

    func body(content: Content) -> some View {
        content
            .onAppear { ThemeManager.shared.systemColorScheme = colorScheme }
            .onChange(of: colorScheme) { _, newValue in
                ThemeManager.shared.systemColorScheme = newValue
            }
    }
}

extension View {
    func observingSystemColorScheme() -> some View {
        modifier(SystemColorSchemeObserver())
    }
}
