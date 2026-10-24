import AppIntents
import Foundation

/// "Quelles sont les dernières sorties de mes auteurs suivis ?" — same out-of-process, spoken-list
/// pattern as `PendingRequestsCountIntent`/`ReadyToReadCountIntent`: caps the list at 3 titles
/// then "et N autres" so a prolific week doesn't turn into an unreadable wall of text.
struct AuthorRecentReleasesIntent: AppIntent {
    static let title: LocalizedStringResource = "Dernières sorties des auteurs suivis"
    static let openAppWhenRun: Bool = false

    func perform() async throws -> some IntentResult & ProvidesDialog {
        guard let client = await IntentAuth.client() else {
            return .result(dialog: "Aucun compte EbookRequest connecté sur cet appareil.")
        }

        do {
            let releases = try await AuthorsService(client: client).recentReleases()
            return .result(dialog: IntentDialog(stringLiteral: Self.dialog(for: releases)))
        } catch let error as APIError {
            return .result(dialog: IntentDialog(stringLiteral: error.errorDescription ?? "Impossible de récupérer les dernières sorties."))
        } catch {
            return .result(dialog: "Impossible de récupérer les dernières sorties.")
        }
    }

    private static func dialog(for releases: [AuthorReleaseNotification]) -> String {
        guard !releases.isEmpty else { return "Aucune nouvelle sortie détectée pour le moment." }

        let shown = releases.prefix(3).map { "« \($0.title) » de \($0.author)" }
        let list = shown.joined(separator: ", ")
        let remaining = releases.count - shown.count

        if remaining > 0 {
            return "Dernières sorties détectées : \(list), et \(remaining) autre\(remaining > 1 ? "s" : "")."
        }
        return "Dernières sorties détectées : \(list)."
    }
}
