import AppIntents

/// Same routing as the Home Screen quick actions (`AppDelegate`/`RootView`), just reachable
/// from Siri and the Shortcuts app too. `openAppWhenRun` brings the app to the foreground,
/// where `perform()` posts the shared `.shortcutAction` notification `RootView` already
/// listens to — no separate handling path to maintain.

struct OpenRequestsIntent: AppIntent {
    static let title: LocalizedStringResource = "Voir mes demandes"
    static let openAppWhenRun: Bool = true

    func perform() async throws -> some IntentResult {
        NotificationCenter.default.post(name: .shortcutAction, object: ShortcutType.requests)
        return .result()
    }
}

struct OpenNewRequestIntent: AppIntent {
    static let title: LocalizedStringResource = "Nouvelle demande"
    static let openAppWhenRun: Bool = true

    func perform() async throws -> some IntentResult {
        NotificationCenter.default.post(name: .shortcutAction, object: ShortcutType.newRequest)
        return .result()
    }
}

struct OpenLibraryIntent: AppIntent {
    static let title: LocalizedStringResource = "Ouvrir ma bibliothèque"
    static let openAppWhenRun: Bool = true

    func perform() async throws -> some IntentResult {
        NotificationCenter.default.post(name: .shortcutAction, object: ShortcutType.readingLibrary)
        return .result()
    }
}

struct OpenNotificationsIntent: AppIntent {
    static let title: LocalizedStringResource = "Voir mes notifications"
    static let openAppWhenRun: Bool = true

    func perform() async throws -> some IntentResult {
        NotificationCenter.default.post(name: .shortcutAction, object: ShortcutType.notifications)
        return .result()
    }
}

struct EbookRequestShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: OpenNewRequestIntent(),
            phrases: [
                "Nouvelle demande dans \(.applicationName)",
                "Crée une demande dans \(.applicationName)"
            ],
            shortTitle: "Nouvelle demande",
            systemImageName: "plus.circle"
        )
        AppShortcut(
            intent: OpenRequestsIntent(),
            phrases: [
                "Voir mes demandes dans \(.applicationName)",
                "Mes demandes dans \(.applicationName)"
            ],
            shortTitle: "Mes demandes",
            systemImageName: "list.bullet.rectangle"
        )
        AppShortcut(
            intent: OpenLibraryIntent(),
            phrases: [
                "Ouvre ma bibliothèque dans \(.applicationName)"
            ],
            shortTitle: "Bibliothèque",
            systemImageName: "books.vertical"
        )
        AppShortcut(
            intent: OpenNotificationsIntent(),
            phrases: [
                "Mes notifications dans \(.applicationName)"
            ],
            shortTitle: "Notifications",
            systemImageName: "bell"
        )
        // Free-text `String` parameters (`bookTitle`/`author`) can't be embedded in a phrase's
        // interpolation slot — only `AppEntity`/`AppEnum` types can. Siri still prompts for
        // both, one at a time, once the shortcut is triggered by this plain phrase.
        AppShortcut(
            intent: CreateBookRequestIntent(),
            phrases: [
                "Nouvelle demande de livre dans \(.applicationName)",
                "Demande un livre dans \(.applicationName)"
            ],
            shortTitle: "Nouvelle demande (vocal)",
            systemImageName: "text.book.closed"
        )
        // `source` (an AppEnum) can be embedded directly in the phrase — unlike `bookTitle`
        // (free `String`), which Siri always has to ask for separately afterward regardless
        // of phrasing, see `CreateBookRequestIntent`.
        AppShortcut(
            intent: DirectDownloadBookIntent(),
            phrases: [
                "Recherche sur \(\.$source) dans \(.applicationName)"
            ],
            shortTitle: "Recherche directe",
            systemImageName: "bolt.fill"
        )
        AppShortcut(
            intent: DirectDownloadByAuthorIntent(),
            phrases: [
                "Parcourir un auteur sur Valentine dans \(.applicationName)",
                "Recherche un auteur sur Valentine dans \(.applicationName)"
            ],
            shortTitle: "Parcourir un auteur",
            systemImageName: "person.text.rectangle"
        )
        // `openAppWhenRun: false` — Siri answers out loud without launching the app, unlike
        // every shortcut above.
        AppShortcut(
            intent: PendingRequestsCountIntent(),
            phrases: [
                "Combien de demandes en attente dans \(.applicationName)",
                "Mes demandes en attente dans \(.applicationName)"
            ],
            shortTitle: "Demandes en attente",
            systemImageName: "clock"
        )
        AppShortcut(
            intent: CurrentlyReadingIntent(),
            phrases: [
                "Qu'est-ce que je suis en train de lire dans \(.applicationName)",
                "Ma lecture en cours dans \(.applicationName)"
            ],
            shortTitle: "Lecture en cours",
            systemImageName: "book"
        )
        AppShortcut(
            intent: RequestQuotaIntent(),
            phrases: [
                "Quel est mon quota de demandes dans \(.applicationName)",
                "Mon quota dans \(.applicationName)"
            ],
            shortTitle: "Mon quota",
            systemImageName: "gauge.with.dots.needle.50percent"
        )
    }
}
