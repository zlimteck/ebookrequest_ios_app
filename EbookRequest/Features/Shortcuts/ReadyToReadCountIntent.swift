import AppIntents
import SwiftUI

/// "Combien de livres prêts à lire ?" — "prêt à lire" mirrors the widget's own definition
/// (`WidgetSnapshot.recentCompleted`): a completed request with something to actually download.
/// Answered with both a spoken dialog and a small visual snippet (`ShowsSnippetView`) listing the
/// titles, so this reads as more than a bare number when Siri shows its response on screen.
struct ReadyToReadCountIntent: AppIntent {
    static let title: LocalizedStringResource = "Livres prêts à lire"
    static let openAppWhenRun: Bool = false

    func perform() async throws -> some IntentResult & ProvidesDialog & ShowsSnippetView {
        guard let client = await IntentAuth.client() else {
            return .result(dialog: "Aucun compte EbookRequest connecté sur cet appareil.", view: ReadyToReadSnippetView(books: []))
        }

        do {
            let requests = try await RequestsService(client: client).myRequests(status: .completed)
            let ready = requests.filter(\.hasDownloadableContent)
            return .result(dialog: IntentDialog(stringLiteral: Self.dialog(for: ready)), view: ReadyToReadSnippetView(books: Array(ready.prefix(5))))
        } catch let error as APIError {
            return .result(dialog: IntentDialog(stringLiteral: error.errorDescription ?? "Impossible de récupérer tes livres."), view: ReadyToReadSnippetView(books: []))
        } catch {
            return .result(dialog: "Impossible de récupérer tes livres.", view: ReadyToReadSnippetView(books: []))
        }
    }

    private static func dialog(for ready: [BookRequest]) -> String {
        guard !ready.isEmpty else { return "Aucun livre prêt à lire pour le moment." }
        let count = ready.count == 1 ? "1 livre prêt à lire" : "\(ready.count) livres prêts à lire"
        let shown = ready.prefix(3).map { "« \($0.title) »" }.joined(separator: ", ")
        let remaining = ready.count - min(ready.count, 3)
        return remaining > 0 ? "\(count) : \(shown), et \(remaining) autre\(remaining > 1 ? "s" : "")." : "\(count) : \(shown)."
    }
}

private struct ReadyToReadSnippetView: View {
    let books: [BookRequest]

    var body: some View {
        if books.isEmpty {
            Label("Aucun livre prêt à lire", systemImage: "books.vertical")
                .padding()
        } else {
            VStack(alignment: .leading, spacing: 10) {
                ForEach(books) { book in
                    HStack(spacing: 10) {
                        Image(systemName: "book.closed.fill")
                            .foregroundStyle(.secondary)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(book.title).font(.subheadline.weight(.semibold)).lineLimit(1)
                            Text(book.author).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                        }
                    }
                }
            }
            .padding()
        }
    }
}
