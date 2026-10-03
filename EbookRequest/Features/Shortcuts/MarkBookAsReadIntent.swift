import AppIntents
import Foundation

/// "Marque [livre] comme lu" — Siri resolves `book` by real title thanks to `BookEntity`'s
/// `EntityQuery` (autocompletion against the actual library, not free dictation), then this
/// pushes the status change the same way `ReadingLibraryViewModel.setStatus` does.
struct MarkBookAsReadIntent: AppIntent {
    static let title: LocalizedStringResource = "Marquer un livre comme lu"
    static let openAppWhenRun: Bool = false

    @Parameter(title: "Livre")
    var book: BookEntity

    static var parameterSummary: some ParameterSummary {
        Summary("Marquer \(\.$book) comme lu")
    }

    func perform() async throws -> some IntentResult & ProvidesDialog {
        guard let client = await IntentAuth.client() else {
            return .result(dialog: "Aucun compte EbookRequest connecté sur cet appareil.")
        }

        do {
            _ = try await ReadingService(client: client).update(id: book.id, status: .read)
            return .result(dialog: "« \(book.title) » marqué comme lu.")
        } catch let error as APIError {
            return .result(dialog: IntentDialog(stringLiteral: error.errorDescription ?? "Échec de la mise à jour."))
        } catch {
            return .result(dialog: "Échec de la mise à jour.")
        }
    }
}
