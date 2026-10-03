import AppIntents
import SwiftUI

/// "Qu'est-ce que je suis en train de lire ?" — answered directly by Siri, without opening the
/// app. Mirrors `ProfileViewModel.loadReadingHighlights()`'s exact heuristic for "currently
/// reading" (unread + some progress, most recently active) so this says the same thing the
/// Profile screen and the widget would show. Also shows a small progress snippet
/// (`ShowsSnippetView`) alongside the spoken answer.
struct CurrentlyReadingIntent: AppIntent {
    static let title: LocalizedStringResource = "Lecture en cours"
    static let openAppWhenRun: Bool = false

    func perform() async throws -> some IntentResult & ProvidesDialog & ShowsSnippetView {
        guard let client = await IntentAuth.client() else {
            return .result(dialog: "Aucun compte EbookRequest connecté sur cet appareil.", view: CurrentlyReadingSnippetView(entry: nil))
        }

        do {
            let entries = try await ReadingService(client: client).list()
            let currentlyReading = entries
                .filter { $0.status == .unread && $0.readingProgress > 0 }
                .max { lhs, rhs in Self.lastActivity(lhs) < Self.lastActivity(rhs) }

            guard let currentlyReading else {
                return .result(dialog: "Aucune lecture en cours.", view: CurrentlyReadingSnippetView(entry: nil))
            }
            let dialog = "« \(currentlyReading.title) » de \(currentlyReading.author), à \(currentlyReading.readingProgress) %."
            return .result(dialog: IntentDialog(stringLiteral: dialog), view: CurrentlyReadingSnippetView(entry: currentlyReading))
        } catch let error as APIError {
            return .result(dialog: IntentDialog(stringLiteral: error.errorDescription ?? "Impossible de récupérer ta lecture en cours."), view: CurrentlyReadingSnippetView(entry: nil))
        } catch {
            return .result(dialog: "Impossible de récupérer ta lecture en cours.", view: CurrentlyReadingSnippetView(entry: nil))
        }
    }

    private static func lastActivity(_ entry: ReadingEntry) -> Date {
        entry.updatedAt ?? entry.createdAt
    }
}

private struct CurrentlyReadingSnippetView: View {
    let entry: ReadingEntry?

    var body: some View {
        if let entry {
            VStack(alignment: .leading, spacing: 8) {
                Text(entry.title).font(.headline).lineLimit(2)
                Text(entry.author).font(.subheadline).foregroundStyle(.secondary)
                ProgressView(value: Double(entry.readingProgress), total: 100)
                Text("\(entry.readingProgress) % lu").font(.caption).foregroundStyle(.secondary)
            }
            .padding()
        } else {
            Label("Aucune lecture en cours", systemImage: "book").padding()
        }
    }
}
