import AppIntents
import WidgetKit
import Foundation

/// Interactive widget button (`Button(intent:)` on a "prêt à lire" row, see
/// `EbookRequestWidget.swift`'s `CompletedRow`) — marks that book read without leaving the
/// widget. Runs inside the widget extension's own process (unlike every intent under
/// `Features/Shortcuts`, which runs in the main app), so it needs its own copy of the handful of
/// networking/keychain files pulled into this target — see the comment on
/// `EbookRequestWidgetExtension` in `project.yml` for why that's safe to do.
///
/// Deliberately not registered as an `AppShortcut`/Siri phrase — this exists purely to back a
/// widget tap, identified by `requestId` (a `BookRequest.id`, the only thing `WidgetSnapshot`
/// actually carries about a completed book) rather than resolving a `BookEntity`, since a
/// widget button sets its intent's parameters programmatically, with no Siri parameter
/// resolution step to go through.
struct MarkRequestAsReadIntent: AppIntent {
    static let title: LocalizedStringResource = "Marquer comme lu"

    @Parameter(title: "Identifiant de la demande")
    var requestId: String

    init() {}

    init(requestId: String) {
        self.requestId = requestId
    }

    func perform() async throws -> some IntentResult {
        defer { WidgetCenter.shared.reloadTimelines(ofKind: "EbookRequestWidget") }

        guard let credentials = CredentialsStore().load() else { return .result() }
        let client = APIClient()
        await client.configure(baseURL: credentials.serverURL, accessToken: credentials.accessToken)
        let service = ReadingService(client: client)

        if let entries = try? await service.list(),
           let entry = entries.first(where: { $0.linkedRequest?.id == requestId }) {
            _ = try? await service.update(id: entry.id, status: .read)
        }

        // Best-effort local patch so the widget reflects the change immediately on its next
        // timeline reload, without waiting for the main app to relaunch and rewrite the
        // snapshot itself (which only happens from `ProfileViewModel`/`WidgetSnapshotUpdater`).
        if var snapshot = WidgetSharedStore.loadSnapshot() {
            snapshot.recentCompleted?.removeAll { $0.id == requestId }
            WidgetSharedStore.save(snapshot)
        }

        return .result()
    }
}
