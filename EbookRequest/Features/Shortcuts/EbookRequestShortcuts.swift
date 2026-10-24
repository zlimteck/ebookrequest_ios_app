import AppIntents

/// Same routing as the Home Screen quick actions (`AppDelegate`/`RootView`), just reachable
/// from Siri and the Shortcuts app too. `openAppWhenRun` brings the app to the foreground,
/// where `perform()` posts the shared `.shortcutAction` notification `RootView` already
/// listens to — no separate handling path to maintain.
///
/// `@MainActor` on every `perform()` below (not the type itself — that trips a Swift 6
/// "conformance crosses into main actor-isolated code" error, since `AppIntent`'s own
/// requirements aren't MainActor-isolated): `perform()` has no actor guarantee by default and
/// can run on a background thread, but `RootView`'s `.onReceive` turns this notification
/// straight into a `@State` write (`selection = ...`) — SwiftUI requires that on the main
/// thread ("Publishing changes from background threads is not allowed"), which fired as a
/// real runtime warning in practice.

struct OpenRequestsIntent: AppIntent {
    static let title: LocalizedStringResource = "Voir mes demandes"
    static let openAppWhenRun: Bool = true

    @MainActor
    func perform() async throws -> some IntentResult {
        NotificationCenter.default.post(name: .shortcutAction, object: ShortcutType.requests)
        return .result()
    }
}

struct OpenNewRequestIntent: AppIntent {
    static let title: LocalizedStringResource = "Nouvelle demande"
    static let openAppWhenRun: Bool = true

    @MainActor
    func perform() async throws -> some IntentResult {
        NotificationCenter.default.post(name: .shortcutAction, object: ShortcutType.newRequest)
        return .result()
    }
}

struct OpenLibraryIntent: AppIntent {
    static let title: LocalizedStringResource = "Ouvrir ma bibliothèque"
    static let openAppWhenRun: Bool = true

    @MainActor
    func perform() async throws -> some IntentResult {
        NotificationCenter.default.post(name: .shortcutAction, object: ShortcutType.readingLibrary)
        return .result()
    }
}

struct OpenNotificationsIntent: AppIntent {
    static let title: LocalizedStringResource = "Voir mes notifications"
    static let openAppWhenRun: Bool = true

    @MainActor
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
        // `OpenLibraryIntent`/`OpenNotificationsIntent` deliberately have no `AppShortcut` entry
        // (Apple caps an app at 10) — plain navigation is the least useful thing to ask Siri for
        // versus the data-answering/action intents below, which are the whole point of using
        // voice instead of just tapping a tab. Both intents still exist and can be added manually
        // from the Shortcuts app; they just aren't proactively suggested or donated a phrase.
        //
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
        AppShortcut(
            intent: ReadyToReadCountIntent(),
            phrases: [
                "Combien de livres prêts à lire dans \(.applicationName)",
                "Mes livres prêts à lire dans \(.applicationName)"
            ],
            shortTitle: "Livres prêts à lire",
            systemImageName: "checkmark.circle"
        )
        // `book` (a `BookEntity`) can be embedded directly in the phrase, same reasoning as
        // `source` on `DirectDownloadBookIntent` — unlike `bookTitle` on `CreateBookRequestIntent`
        // (a free `String`), an `AppEntity` parameter resolves through Siri's own picker/
        // autocompletion against the real library, not dictation.
        AppShortcut(
            intent: MarkBookAsReadIntent(),
            phrases: [
                "Marque \(\.$book) comme lu dans \(.applicationName)"
            ],
            shortTitle: "Marquer comme lu",
            systemImageName: "checkmark.circle.fill"
        )
        // `FollowAuthorIntent`/`AuthorRecentReleasesIntent` (Auteurs suivis) deliberately have no
        // entry here either — the 10-`AppShortcut` cap mentioned above is already reached by the
        // 10 entries above. Same treatment as `OpenLibraryIntent`/`OpenNotificationsIntent`: both
        // intents still exist, still work, and can still be added manually from the Shortcuts
        // app or found by Siri through their own `title`, just not proactively suggested with a
        // built-in phrase. If a voice phrase is wanted for one of these, drop the least useful
        // existing entry above first rather than exceeding the cap.
    }
}
