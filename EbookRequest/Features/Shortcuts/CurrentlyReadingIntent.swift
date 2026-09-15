import AppIntents
import Foundation

/// "Qu'est-ce que je suis en train de lire ?" — answered directly by Siri, without opening the
/// app. Mirrors `ProfileViewModel.loadReadingHighlights()`'s exact heuristic for "currently
/// reading" (unread + some progress, most recently active) so this says the same thing the
/// Profile screen and the widget would show.
struct CurrentlyReadingIntent: AppIntent {
    static let title: LocalizedStringResource = "Lecture en cours"
    static let openAppWhenRun: Bool = false

    func perform() async throws -> some IntentResult & ProvidesDialog {
        guard let credentials = CredentialsStore().load() else {
            return .result(dialog: "Aucun compte EbookRequest connecté sur cet appareil.")
        }

        let client = APIClient()
        await client.configure(baseURL: credentials.serverURL, accessToken: credentials.accessToken)

        do {
            let entries = try await ReadingService(client: client).list()
            let currentlyReading = entries
                .filter { $0.status == .unread && $0.readingProgress > 0 }
                .max { lhs, rhs in Self.lastActivity(lhs) < Self.lastActivity(rhs) }

            guard let currentlyReading else {
                return .result(dialog: "Aucune lecture en cours.")
            }
            return .result(dialog: "« \(currentlyReading.title) » de \(currentlyReading.author), à \(currentlyReading.readingProgress) %.")
        } catch let error as APIError {
            return .result(dialog: IntentDialog(stringLiteral: error.errorDescription ?? "Impossible de récupérer ta lecture en cours."))
        } catch {
            return .result(dialog: "Impossible de récupérer ta lecture en cours.")
        }
    }

    private static func lastActivity(_ entry: ReadingEntry) -> Date {
        entry.updatedAt ?? entry.createdAt
    }
}
