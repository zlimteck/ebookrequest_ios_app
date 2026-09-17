import AppIntents
import Foundation

/// "Quel est mon quota de demandes ?" — answered directly by Siri, without opening the app.
/// Same out-of-process pattern as `PendingRequestsCountIntent`/`CurrentlyReadingIntent`.
/// Mentions the personal Valentine quota too, when relevant (shared admin account + an
/// admin-configured personal limit), matching the merged "quota du compte + part
/// personnelle" display already used in `NewRequestView`'s Valentine search mode.
struct RequestQuotaIntent: AppIntent {
    static let title: LocalizedStringResource = "Mon quota de demandes"
    static let openAppWhenRun: Bool = false

    func perform() async throws -> some IntentResult & ProvidesDialog {
        guard let credentials = CredentialsStore().load() else {
            return .result(dialog: "Aucun compte EbookRequest connecté sur cet appareil.")
        }

        let client = APIClient()
        await client.configure(baseURL: credentials.serverURL, accessToken: credentials.accessToken)

        do {
            let quota = try await RequestsService(client: client).quota()
            var dialog = Self.dialog(for: quota)

            if let valentine = try? await UserService(client: client).valentineQuota(),
               let personal = valentine.personalLimit, !personal.unlimited {
                dialog += " Sur le compte Valentine partagé, \(personal.used) sur \(personal.limit) utilisées."
            }

            return .result(dialog: IntentDialog(stringLiteral: dialog))
        } catch let error as APIError {
            return .result(dialog: IntentDialog(stringLiteral: error.errorDescription ?? "Impossible de récupérer ton quota."))
        } catch {
            return .result(dialog: "Impossible de récupérer ton quota.")
        }
    }

    private static func dialog(for quota: RequestQuota) -> String {
        if quota.unlimited { return "Ton quota de demandes est illimité." }
        let remaining = quota.remaining ?? max(0, quota.limit - quota.used)
        return "\(quota.used) sur \(quota.limit) demandes utilisées sur les \(quota.days) derniers jours, il t'en reste \(remaining)."
    }
}
