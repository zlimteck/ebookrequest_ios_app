import AppIntents
import Foundation

/// "Combien de demandes en attente ?" — answered directly by Siri (spoken dialog), without
/// opening the app. Same out-of-process pattern as `CreateBookRequestIntent`: bootstraps its
/// own `APIClient` from the stored credentials since there's no running `RootView` to delegate
/// to.
struct PendingRequestsCountIntent: AppIntent {
    static let title: LocalizedStringResource = "Demandes en attente"
    static let openAppWhenRun: Bool = false

    func perform() async throws -> some IntentResult & ProvidesDialog {
        guard let credentials = CredentialsStore().load() else {
            return .result(dialog: "Aucun compte EbookRequest connecté sur cet appareil.")
        }

        let client = APIClient()
        await client.configure(baseURL: credentials.serverURL, accessToken: credentials.accessToken)

        do {
            let pending = try await RequestsService(client: client).myRequests(status: .pending)
            return .result(dialog: IntentDialog(stringLiteral: Self.dialog(for: pending)))
        } catch let error as APIError {
            return .result(dialog: IntentDialog(stringLiteral: error.errorDescription ?? "Impossible de récupérer tes demandes."))
        } catch {
            return .result(dialog: "Impossible de récupérer tes demandes.")
        }
    }

    /// Caps the spoken list at 3 titles (then "et N autres") so a large queue doesn't turn
    /// into an unreadable wall of text through Siri.
    private static func dialog(for pending: [BookRequest]) -> String {
        guard !pending.isEmpty else { return "Aucune demande en attente." }

        let shown = pending.prefix(3).map { "« \($0.title) »" }
        let list = shown.joined(separator: ", ")
        let remaining = pending.count - shown.count

        let count = pending.count == 1 ? "1 demande en attente" : "\(pending.count) demandes en attente"
        if remaining > 0 {
            return "\(count) : \(list), et \(remaining) autre\(remaining > 1 ? "s" : "")."
        }
        return "\(count) : \(list)."
    }
}
