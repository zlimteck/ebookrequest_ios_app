import SwiftUI

/// Single native navigation surface for iPhone and iPad: one `TabView` built from the
/// modern `Tab` API with `.tabViewStyle(.sidebarAdaptable)`. The system renders it as a
/// standard bottom tab bar on iPhone and, on iPad, as a real native sidebar that the user
/// can collapse into a floating top tab bar with the system's own toggle — genuine system
/// chrome, not a hand-built approximation. Only the *content* screens adopt the dark
/// dashboard design.
///
/// On iPhone's compact tab bar, iOS shows "More" as soon as there are more than 5 tabs
/// *total* — even ones marked `.hidden` for `.tabBar` still count toward that threshold —
/// and a tab reached through "More" gets pushed on top of an extra navigation layer,
/// showing a second back button above its own toolbar. `.recommendations` on top of the
/// 4 core sections is already at that limit, so it's left out of the compact tab bar
/// entirely rather than merely hidden from it (reachable instead from `RequestListView`).
/// `.admin` isn't a tab at all — admins reach it via a link in `ProfileView` — since it's
/// only relevant to a subset of users and doesn't deserve permanent chrome real estate.
struct RootView: View {
    @Environment(SessionManager.self) private var session
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @State private var selection: AppSection? = .requests
    @State private var whatsNewEntry: AppChangelogEntry?
    @AppStorage("lastSeenChangelogVersion") private var lastSeenChangelogVersion = ""

    var body: some View {
        TabView(selection: Binding(get: { selection ?? .requests }, set: { selection = $0 })) {
            ForEach(AppSection.tabSections) { section in
                tab(for: section)
            }

            if horizontalSizeClass != .compact {
                tab(for: .recommendations)
                    .defaultVisibility(.hidden, for: .tabBar)
            }
        }
        .tabViewStyle(.sidebarAdaptable)
        .tint(AppTheme.brand)
        .onReceive(NotificationCenter.default.publisher(for: .shortcutAction)) { notification in
            guard let type = notification.object as? String else { return }
            handleShortcut(type)
        }
        .task {
            if let type = UserDefaults.standard.string(forKey: AppDelegate.pendingShortcutDefaultsKey) {
                UserDefaults.standard.removeObject(forKey: AppDelegate.pendingShortcutDefaultsKey)
                handleShortcut(type)
            }
        }
        .task { checkForWhatsNew() }
        .sheet(item: $whatsNewEntry) { entry in
            WhatsNewSheet(entry: entry)
        }
    }

    /// Shown once per version, only after an actual *update* — never on a brand first install
    /// (nothing to compare against yet, so there's nothing "new" to announce) and never twice
    /// for the same version (each dismissal — including a swipe-down — persists the version via
    /// `.sheet(item:)`'s binding going back to `nil`, see below).
    private func checkForWhatsNew() {
        let currentVersion = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? ""
        guard !currentVersion.isEmpty, currentVersion != lastSeenChangelogVersion else { return }

        // Only pop the sheet when there was a previously-seen version at all (a real update) —
        // a brand first install has nothing to compare against, so nothing counts as "new".
        if !lastSeenChangelogVersion.isEmpty {
            whatsNewEntry = AppChangelogEntry.all.first { $0.version == currentVersion } ?? AppChangelogEntry.all.first
        }
        lastSeenChangelogVersion = currentVersion
    }

    private func handleShortcut(_ type: String) {
        switch type {
        case ShortcutType.requests:
            selection = .requests
        case ShortcutType.newRequest:
            selection = .requests
            NotificationCenter.default.post(name: .presentNewRequest, object: nil)
        case ShortcutType.notifications:
            selection = .notifications
        case ShortcutType.readingLibrary:
            selection = .readingLibrary
        default:
            break
        }
    }

    private func tab(for section: AppSection) -> some TabContent<AppSection> {
        Tab(section.tabTitle, systemImage: section.symbolName, value: section) {
            NavigationStack {
                SectionDetailView(section: section)
            }
        }
        .badge(badgeCount(for: section))
    }

    private func badgeCount(for section: AppSection) -> Int {
        guard section == .notifications else { return 0 }
        return session.unseenNotificationsCount
    }
}

/// Resolves an `AppSection` to its root feature view.
struct SectionDetailView: View {
    let section: AppSection

    var body: some View {
        switch section {
        case .requests:
            RequestListView()
        case .newRequest:
            NewRequestView()
        case .readingLibrary:
            ReadingLibraryView()
        case .notifications:
            NotificationsView()
        case .recommendations:
            RecommendationsView()
        case .profile:
            ProfileView()
        case .admin:
            AdminHomeView()
        }
    }
}
