import AppIntents
import Foundation

/// Creates a book request directly from Siri/Shortcuts without opening the app —
/// `openAppWhenRun = false` means this runs out-of-process, so unlike the other intents in
/// `EbookRequestShortcuts` (which just post a notification for a running `RootView` to pick
/// up), this bootstraps its own `APIClient` from the stored credentials directly, the same
/// way `BackgroundRefreshService` does.
///
/// No shelf parameter is asked for: the server already applies whichever Calibre shelves are
/// marked "par défaut" in Réglages once the book is pushed, so a plain title + author is
/// enough — see `POST /api/requests`'s `selectedShelves` handling (`bookRequestController.js`).
struct CreateBookRequestIntent: AppIntent {
    static let title: LocalizedStringResource = "Nouvelle demande de livre"
    static let openAppWhenRun: Bool = false

    @Parameter(title: "Titre")
    var bookTitle: String

    @Parameter(title: "Auteur")
    var author: String

    static var parameterSummary: some ParameterSummary {
        Summary("Demander \(\.$bookTitle) de \(\.$author)")
    }

    func perform() async throws -> some IntentResult & ProvidesDialog {
        guard let credentials = CredentialsStore().load() else {
            return .result(dialog: "Aucun compte EbookRequest connecté sur cet appareil.")
        }

        let client = APIClient()
        await client.configure(baseURL: credentials.serverURL, accessToken: credentials.accessToken)
        let service = RequestsService(client: client)

        let payload = NewRequestPayload(
            title: bookTitle, author: author, link: "", thumbnail: nil, description: nil,
            pageCount: nil, publishedDate: nil, format: .unspecified, category: .ebook
        )

        do {
            _ = try await service.create(payload)
            return .result(dialog: "Demande créée pour « \(bookTitle) ».")
        } catch let error as APIError {
            return .result(dialog: IntentDialog(stringLiteral: error.errorDescription ?? "Échec de la création de la demande."))
        } catch {
            return .result(dialog: "Échec de la création de la demande.")
        }
    }
}
