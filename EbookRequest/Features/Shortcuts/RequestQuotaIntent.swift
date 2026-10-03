import AppIntents
import SwiftUI

/// "Quel est mon quota de demandes ?" — answered directly by Siri, without opening the app.
/// Same out-of-process pattern as `PendingRequestsCountIntent`/`CurrentlyReadingIntent`.
/// Mentions the personal Valentine quota too, when relevant (shared admin account + an
/// admin-configured personal limit), matching the merged "quota du compte + part
/// personnelle" display already used in `NewRequestView`'s Valentine search mode. Also shows a
/// small visual gauge (`ShowsSnippetView`) alongside the spoken answer.
struct RequestQuotaIntent: AppIntent {
    static let title: LocalizedStringResource = "Mon quota de demandes"
    static let openAppWhenRun: Bool = false

    func perform() async throws -> some IntentResult & ProvidesDialog & ShowsSnippetView {
        guard let client = await IntentAuth.client() else {
            return .result(dialog: "Aucun compte EbookRequest connecté sur cet appareil.", view: QuotaSnippetView(quota: nil))
        }

        do {
            let quota = try await RequestsService(client: client).quota()
            var dialog = Self.dialog(for: quota)

            if let valentine = try? await UserService(client: client).valentineQuota(),
               let personal = valentine.personalLimit, !personal.unlimited {
                dialog += " Sur le compte Valentine partagé, \(personal.used) sur \(personal.limit) utilisées."
            }

            return .result(dialog: IntentDialog(stringLiteral: dialog), view: QuotaSnippetView(quota: quota))
        } catch let error as APIError {
            return .result(dialog: IntentDialog(stringLiteral: error.errorDescription ?? "Impossible de récupérer ton quota."), view: QuotaSnippetView(quota: nil))
        } catch {
            return .result(dialog: "Impossible de récupérer ton quota.", view: QuotaSnippetView(quota: nil))
        }
    }

    private static func dialog(for quota: RequestQuota) -> String {
        if quota.unlimited { return "Ton quota de demandes est illimité." }
        let remaining = quota.remaining ?? max(0, quota.limit - quota.used)
        return "\(quota.used) sur \(quota.limit) demandes utilisées sur les \(quota.days) derniers jours, il t'en reste \(remaining)."
    }
}

private struct QuotaSnippetView: View {
    let quota: RequestQuota?

    var body: some View {
        if let quota, !quota.unlimited {
            let progress = Double(quota.used) / Double(max(quota.limit, 1))
            VStack(alignment: .leading, spacing: 8) {
                Text("Quota de demandes").font(.subheadline.weight(.semibold))
                ProgressView(value: min(progress, 1))
                Text("\(quota.used) / \(quota.limit) sur \(quota.days) jours").font(.caption).foregroundStyle(.secondary)
            }
            .padding()
        } else {
            Label("Quota illimité", systemImage: "infinity").padding()
        }
    }
}
