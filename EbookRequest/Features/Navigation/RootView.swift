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
    @State private var readingLibraryPath = NavigationPath()
    @State private var requestsPath = NavigationPath()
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
        .onReceive(NotificationCenter.default.publisher(for: .openReadingEntry)) { _ in
            selection = .readingLibrary
        }
        // Covers the warm-launch Spotlight-on-a-request path (`SceneDelegate.scene(_:continue:)`),
        // which has no access to this view's own state and so can't switch tabs itself before
        // posting. Redundant with (and harmless alongside) every other `.openRequest` poster,
        // which already sets `selection = .requests` itself before posting.
        .onReceive(NotificationCenter.default.publisher(for: .openRequest)) { _ in
            selection = .requests
        }
        // Covers the warm-launch Handoff-search path (`SceneDelegate.scene(_:continue:)`), same
        // reasoning as the `.openRequest` listener above.
        .onReceive(NotificationCenter.default.publisher(for: .continueSearchHandoff)) { _ in
            selection = .requests
        }
        .onReceive(NotificationCenter.default.publisher(for: .continueReadingHandoff)) { _ in
            selection = .requests
        }
        .onReceive(NotificationCenter.default.publisher(for: .switchTab)) { notification in
            guard let rawValue = notification.object as? String, let section = AppSection(rawValue: rawValue) else { return }
            selection = section
        }
        .onOpenURL { url in
            handleWidgetURL(url)
        }
        .onReceive(NotificationCenter.default.publisher(for: .openAppURL)) { notification in
            guard let string = notification.object as? String, let url = URL(string: string) else { return }
            UserDefaults.standard.removeObject(forKey: AppDelegate.pendingPushURLDefaultsKey)
            handleWidgetURL(url)
        }
        .task {
            if let type = UserDefaults.standard.string(forKey: AppDelegate.pendingShortcutDefaultsKey) {
                UserDefaults.standard.removeObject(forKey: AppDelegate.pendingShortcutDefaultsKey)
                handleShortcut(type)
            }
            if let string = UserDefaults.standard.string(forKey: AppDelegate.pendingPushURLDefaultsKey), let url = URL(string: string) {
                UserDefaults.standard.removeObject(forKey: AppDelegate.pendingPushURLDefaultsKey)
                handleWidgetURL(url)
            }
            if let itemId = UserDefaults.standard.string(forKey: AppDelegate.pendingSpotlightEntryDefaultsKey) {
                UserDefaults.standard.removeObject(forKey: AppDelegate.pendingSpotlightEntryDefaultsKey)
                // The prefix set by `SpotlightIndexer.requestIdentifierPrefix` tells a request
                // item apart from a (bare-id) reading-entry one.
                if itemId.hasPrefix(SpotlightIndexer.requestIdentifierPrefix) {
                    let requestId = String(itemId.dropFirst(SpotlightIndexer.requestIdentifierPrefix.count))
                    selection = .requests
                    try? await Task.sleep(for: .milliseconds(300))
                    NotificationCenter.default.post(name: .openRequest, object: requestId)
                } else {
                    selection = .readingLibrary
                    // `ReadingLibraryView` isn't mounted yet on a cold launch — its own `.task` isn't
                    // registered to receive `.openReadingEntry` until after this `selection` change
                    // triggers SwiftUI to build it, hence the beat of delay before re-posting.
                    try? await Task.sleep(for: .milliseconds(300))
                    NotificationCenter.default.post(name: .openReadingEntry, object: itemId)
                }
            }
            if let handoff = UserDefaults.standard.dictionary(forKey: AppDelegate.pendingHandoffDefaultsKey) as? [String: String] {
                UserDefaults.standard.removeObject(forKey: AppDelegate.pendingHandoffDefaultsKey)
                selection = .requests
                try? await Task.sleep(for: .milliseconds(300))
                if handoff["type"] == HandoffActivityType.reading, let bookId = handoff["value"] {
                    NotificationCenter.default.post(name: .continueReadingHandoff, object: bookId)
                } else if handoff["type"] == HandoffActivityType.search, let query = handoff["value"] {
                    NotificationCenter.default.post(name: .continueSearchHandoff, object: query)
                }
            }
        }
        .task { checkForWhatsNew() }
        .sheet(item: $whatsNewEntry) { entry in
            WhatsNewSheet(entry: entry)
        }
    }

    /// Shown once per *build*, only after an actual update — never on a brand first install
    /// (nothing to compare against yet, so there's nothing "new" to announce) and never twice
    /// for the same build (each dismissal — including a swipe-down — persists the key via
    /// `.sheet(item:)`'s binding going back to `nil`, see below).
    ///
    /// Keyed on version **and** `CFBundleVersion` (build number), not version alone — a TestFlight
    /// build can ship real fixes/features without a marketing version bump (v0.1.17 (1)→(2)→(3),
    /// same `AppChangelogEntry` gaining bullets across builds as each one shipped), and comparing
    /// only the version string meant anyone already on (1) who'd seen the sheet would never see it
    /// again for (2)/(3), even once the entry's content caught up to describe what actually changed.
    /// The entry lookup still only matches on the bare marketing version — `AppChangelogEntry` has
    /// no per-build granularity, by design (one list of bullets per version, not duplicated per build).
    private func checkForWhatsNew() {
        let currentVersion = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? ""
        let currentBuild = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? ""
        guard !currentVersion.isEmpty else { return }
        let currentKey = "\(currentVersion)+\(currentBuild)"
        guard currentKey != lastSeenChangelogVersion else { return }

        // Only pop the sheet when there was a previously-seen build at all (a real update) —
        // a brand first install has nothing to compare against, so nothing counts as "new".
        if !lastSeenChangelogVersion.isEmpty {
            whatsNewEntry = AppChangelogEntry.all.first { $0.version == currentVersion } ?? AppChangelogEntry.all.first
        }
        lastSeenChangelogVersion = currentKey
    }

    /// Widget taps and pushes naming a request: `ebookrequest://request/<id>` opens its detail. The short delay
    /// lets the Demandes tab mount (when the app was on another tab) before it starts listening.
    /// An achievement-unlock push instead uses `ebookrequest://achievements`, routed to the
    /// Profil tab's own "Succès" screen (see `ProfileView`'s `.openAchievements` listener).
    private func handleWidgetURL(_ url: URL) {
        guard url.scheme == "ebookrequest" else { return }
        if url.host == "achievements" {
            selection = .profile
            Task {
                try? await Task.sleep(for: .milliseconds(300))
                NotificationCenter.default.post(name: .openAchievements, object: nil)
            }
            return
        }
        if url.host == "authors" {
            selection = .profile
            Task {
                try? await Task.sleep(for: .milliseconds(300))
                NotificationCenter.default.post(name: .openAuthors, object: nil)
            }
            return
        }
        if url.host == "reading", let entryId = url.pathComponents.last, entryId != "/" {
            selection = .readingLibrary
            Task {
                try? await Task.sleep(for: .milliseconds(300))
                NotificationCenter.default.post(name: .openReadingEntry, object: entryId)
            }
            return
        }
        if url.host == "admin-request", let requestId = url.pathComponents.last, requestId != "/" {
            selection = .profile
            Task {
                try? await Task.sleep(for: .milliseconds(300))
                NotificationCenter.default.post(name: .openAdminRequest, object: requestId)
            }
            return
        }
        selection = .requests
        guard url.host == "request", let requestId = url.pathComponents.last, requestId != "/" else {
            // No specific request named (the small widget's bare `ebookrequest://requests`,
            // its `widgetURL` for the whole tap area) — switching tabs alone isn't enough if
            // Demandes already had something pushed (a request detail left open before the app
            // was backgrounded): without this, tapping the widget looked like it did nothing,
            // since the tab was already `.requests` and that stale detail screen stayed on top.
            requestsPath = NavigationPath()
            return
        }
        Task {
            try? await Task.sleep(for: .milliseconds(300))
            NotificationCenter.default.post(name: .openRequest, object: requestId)
        }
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
            if section == .requests {
                NavigationStack(path: $requestsPath) {
                    SectionDetailView(section: section, readingLibraryPath: $readingLibraryPath, requestsPath: $requestsPath)
                }
            } else if section == .readingLibrary {
                // Only this tab needs a controllable `path` — a Spotlight tap pushes straight
                // to a `ReadingEntry`'s detail, which `ReadingLibraryView` does itself once it
                // has the matching entry loaded (see its own `.onReceive(.openReadingEntry)`).
                NavigationStack(path: $readingLibraryPath) {
                    SectionDetailView(section: section, readingLibraryPath: $readingLibraryPath, requestsPath: $requestsPath)
                }
            } else {
                NavigationStack {
                    SectionDetailView(section: section, readingLibraryPath: $readingLibraryPath, requestsPath: $requestsPath)
                }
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
    var readingLibraryPath: Binding<NavigationPath>
    var requestsPath: Binding<NavigationPath>

    var body: some View {
        switch section {
        case .requests:
            RequestListView(path: requestsPath)
        case .newRequest:
            NewRequestView()
        case .readingLibrary:
            ReadingLibraryView(path: readingLibraryPath)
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
