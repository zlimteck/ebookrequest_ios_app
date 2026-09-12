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
