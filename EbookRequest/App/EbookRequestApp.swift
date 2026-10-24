import SwiftUI

@main
struct EbookRequestApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @State private var session = SessionManager()

    var body: some Scene {
        WindowGroup {
            RootContainerView()
                .environment(session)
                .observingSystemColorScheme()
                .preferredColorScheme(ThemeManager.shared.colorSchemeOption.resolvedScheme)
                .task { await session.restoreSession() }
        }
        .commands { NavigationCommands() }
    }
}

/// Hardware-keyboard shortcuts — relevant on iPad with an attached keyboard, or Mac Catalyst;
/// invisible/inert without a hardware keyboard (iOS ignores `.commands` with only on-screen
/// touch input, so this doesn't need an `isKeyboardAttached` guard of its own). Posts
/// `.switchTab`/`.shortcutAction` rather than touching any `@State` directly — a `Commands`
/// builder runs outside `RootView`'s own view hierarchy and has no `selection` binding to write
/// to.
struct NavigationCommands: Commands {
    var body: some Commands {
        CommandMenu("Navigation") {
            Button("Mes demandes") { post(.switchTab, AppSection.requests.rawValue) }
                .keyboardShortcut("1", modifiers: .command)
            Button("Bibliothèque") { post(.switchTab, AppSection.readingLibrary.rawValue) }
                .keyboardShortcut("2", modifiers: .command)
            Button("Notifications") { post(.switchTab, AppSection.notifications.rawValue) }
                .keyboardShortcut("3", modifiers: .command)
            Button("Profil") { post(.switchTab, AppSection.profile.rawValue) }
                .keyboardShortcut("4", modifiers: .command)
            Divider()
            Button("Nouvelle demande") { NotificationCenter.default.post(name: .shortcutAction, object: ShortcutType.newRequest) }
                .keyboardShortcut("n", modifiers: .command)
        }
    }

    private func post(_ name: Notification.Name, _ object: String) {
        NotificationCenter.default.post(name: name, object: object)
    }
}

/// Switches between the onboarding flow and the authenticated app shell based on session state.
struct RootContainerView: View {
    @Environment(SessionManager.self) private var session

    var body: some View {
        switch session.state {
        case .unknown:
            LaunchLoadingView()
        case .disconnected:
            ServerSetupView()
        case .connected:
            RootView()
        }
    }
}

/// Mirrors the native launch screen (same logo at the same size and position, same flat
/// `LaunchBackground` fill) while `SessionManager` restores credentials from the Keychain
/// and validates them. Deliberately uses the plain launch-screen color rather than
/// `DashboardBackground()`'s themed gradient: the native launch screen is static (it can't
/// know the user's saved accent color or light/dark override), so painting this screen with
/// the *same* flat color it hands off from is what makes the transition invisible — swapping
/// to the gradient here would just move the "two loading screens" seam one frame later
/// instead of removing it. The full themed background only appears once real content
/// (`RootView`/`ServerSetupView`) is ready to show alongside it.
struct LaunchLoadingView: View {
    var body: some View {
        ZStack {
            Color("LaunchBackground").ignoresSafeArea()

            Image("LaunchLogo")
                .resizable()
                .aspectRatio(contentMode: .fit)
                .frame(width: 200, height: 200)

            VStack {
                Spacer()
                ProgressView()
                    .tint(AppTheme.brand)
                    .padding(.bottom, 80)
            }
        }
    }
}
