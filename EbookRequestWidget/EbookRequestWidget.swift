import WidgetKit
import SwiftUI
import UIKit

struct Provider: TimelineProvider {
    func placeholder(in context: Context) -> SnapshotEntry {
        SnapshotEntry(
            date: Date(),
            snapshot: WidgetSnapshot(
                pendingRequestsCount: 3,
                currentlyReading: .init(title: "Le nom du vent", author: "Patrick Rothfuss", progress: 42),
                updatedAt: Date(),
                recentCompleted: [
                    .init(id: "1", title: "Le nom du vent", author: "Patrick Rothfuss", coverFilename: nil),
                    .init(id: "2", title: "Dune", author: "Frank Herbert", coverFilename: nil),
                ]
            ),
            themeID: "violet"
        )
    }

    func getSnapshot(in context: Context, completion: @escaping (SnapshotEntry) -> Void) {
        completion(currentEntry())
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<SnapshotEntry>) -> Void) {
        // The app pushes a fresh snapshot + reload every time Profile loads, so this scheduled
        // refresh is just a safety net for whenever the app hasn't been opened in a while.
        let nextUpdate = Calendar.current.date(byAdding: .minute, value: 30, to: Date()) ?? Date().addingTimeInterval(1800)
        completion(Timeline(entries: [currentEntry()], policy: .after(nextUpdate)))
    }

    private func currentEntry() -> SnapshotEntry {
        let snapshot = WidgetSharedStore.loadSnapshot()
            ?? WidgetSnapshot(pendingRequestsCount: 0, currentlyReading: nil, updatedAt: Date())
        let themeID = WidgetSharedStore.defaults.string(forKey: "selectedThemeID") ?? "violet"
        return SnapshotEntry(date: Date(), snapshot: snapshot, themeID: themeID)
    }
}

struct SnapshotEntry: TimelineEntry {
    let date: Date
    let snapshot: WidgetSnapshot
    let themeID: String

    var theme: AppThemeOption { AppThemeOption.all.first { $0.id == themeID } ?? .violet }
}

struct EbookRequestWidgetEntryView: View {
    @Environment(\.widgetFamily) private var family
    let entry: SnapshotEntry

    var body: some View {
        Group {
            switch family {
            case .systemSmall:
                SmallWidgetView(entry: entry)
            case .systemLarge:
                LargeWidgetView(entry: entry)
            default:
                MediumWidgetView(entry: entry)
            }
        }
        .containerBackground(for: .widget) {
            LinearGradient(
                colors: [entry.theme.backgroundTop, entry.theme.backgroundMid, entry.theme.backgroundBottom],
                startPoint: .top,
                endPoint: .bottom
            )
        }
    }
}

private func requestURL(_ id: String) -> URL {
    URL(string: "ebookrequest://request/\(id)") ?? URL(string: "ebookrequest://requests")!
}

private struct CoverView: View {
    let book: WidgetSnapshot.CompletedBook
    let theme: AppThemeOption

    var body: some View {
        Group {
            if let filename = book.coverFilename,
               let data = WidgetCoverStore.imageData(filename: filename),
               let image = UIImage(data: data) {
                Image(uiImage: image).resizable().aspectRatio(contentMode: .fill)
            } else {
                ZStack {
                    Color.white.opacity(0.1)
                    Image(systemName: "book.closed.fill").foregroundStyle(theme.brand.opacity(0.8))
                }
            }
        }
        .clipShape(.rect(cornerRadius: 6))
    }
}

private struct CompletedRow: View {
    let book: WidgetSnapshot.CompletedBook
    let theme: AppThemeOption
    var coverHeight: CGFloat = 54

    var body: some View {
        Link(destination: requestURL(book.id)) {
            HStack(spacing: 10) {
                CoverView(book: book, theme: theme)
                    .frame(width: coverHeight * 0.68, height: coverHeight)
                VStack(alignment: .leading, spacing: 2) {
                    Text(book.title)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.white)
                        .lineLimit(2)
                    Text(book.author)
                        .font(.caption2)
                        .foregroundStyle(.white.opacity(0.7))
                        .lineLimit(1)
                }
                Spacer(minLength: 0)
            }
        }
    }
}

private struct SectionLabel: View {
    let text: String
    let theme: AppThemeOption

    var body: some View {
        Text(text)
            .font(.caption2.weight(.semibold))
            .foregroundStyle(theme.brand)
    }
}

private struct PendingCount: View {
    let entry: SnapshotEntry
    var compact = false

    var body: some View {
        VStack(alignment: .leading, spacing: compact ? 4 : 2) {
            Text("\(entry.snapshot.pendingRequestsCount)")
                .font(.system(size: compact ? 30 : 36, weight: .bold, design: .rounded))
                .foregroundStyle(.white)
            Text(compact ? "en attente" : (entry.snapshot.pendingRequestsCount > 1 ? "demandes en attente" : "demande en attente"))
                .font(.caption2)
                .foregroundStyle(.white.opacity(0.7))
        }
    }
}

private struct SmallWidgetView: View {
    let entry: SnapshotEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Image(systemName: "list.bullet.rectangle.fill")
                .font(.title3)
                .foregroundStyle(entry.theme.brand)
            Spacer()
            PendingCount(entry: entry)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .padding()
    }
}

private struct MediumWidgetView: View {
    let entry: SnapshotEntry

    var body: some View {
        HStack(alignment: .top, spacing: 16) {
            VStack(alignment: .leading, spacing: 6) {
                Image(systemName: "list.bullet.rectangle.fill")
                    .font(.title3)
                    .foregroundStyle(entry.theme.brand)
                PendingCount(entry: entry, compact: true)
            }
            .frame(width: 90, alignment: .leading)

            Rectangle()
                .fill(.white.opacity(0.15))
                .frame(width: 1)

            if let books = entry.snapshot.recentCompleted, !books.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    SectionLabel(text: "PRÊTS À LIRE", theme: entry.theme)
                    ForEach(books.prefix(2)) { book in
                        CompletedRow(book: book, theme: entry.theme, coverHeight: 44)
                    }
                    Spacer(minLength: 0)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            } else if let reading = entry.snapshot.currentlyReading {
                VStack(alignment: .leading, spacing: 6) {
                    SectionLabel(text: "EN COURS DE LECTURE", theme: entry.theme)
                    Text(reading.title)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.white)
                        .lineLimit(2)
                    Text(reading.author)
                        .font(.caption2)
                        .foregroundStyle(.white.opacity(0.7))
                        .lineLimit(1)
                    ProgressView(value: Double(reading.progress), total: 100)
                        .tint(entry.theme.brand)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                Text("Aucun livre prêt pour le moment")
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.6))
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .padding()
    }
}

private struct LargeWidgetView: View {
    let entry: SnapshotEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: "books.vertical.fill")
                    .foregroundStyle(entry.theme.brand)
                Text("EbookRequest")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white)
                Spacer()
            }

            HStack {
                PendingCount(entry: entry)
                Spacer()
                Image(systemName: "list.bullet.rectangle.fill")
                    .font(.title2)
                    .foregroundStyle(entry.theme.brand)
            }
            .padding(10)
            .background(.white.opacity(0.08), in: .rect(cornerRadius: 16))

            if let books = entry.snapshot.recentCompleted, !books.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    SectionLabel(text: "PRÊTS À LIRE", theme: entry.theme)
                    ForEach(books.prefix(3)) { book in
                        CompletedRow(book: book, theme: entry.theme, coverHeight: 50)
                    }
                    Spacer(minLength: 0)
                }
                .padding(10)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .background(.white.opacity(0.08), in: .rect(cornerRadius: 16))
            } else if let reading = entry.snapshot.currentlyReading {
                VStack(alignment: .leading, spacing: 8) {
                    SectionLabel(text: "EN COURS DE LECTURE", theme: entry.theme)
                    Text(reading.title)
                        .font(.headline)
                        .foregroundStyle(.white)
                        .lineLimit(2)
                    Text(reading.author)
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.7))
                    ProgressView(value: Double(reading.progress), total: 100)
                        .tint(entry.theme.brand)
                    Text("\(reading.progress)% lu")
                        .font(.caption2)
                        .foregroundStyle(.white.opacity(0.6))
                    Spacer(minLength: 0)
                }
                .padding(14)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .background(.white.opacity(0.08), in: .rect(cornerRadius: 16))
            } else {
                VStack(spacing: 8) {
                    Image(systemName: "book.closed")
                        .font(.title)
                        .foregroundStyle(.white.opacity(0.35))
                    Text("Aucun livre prêt pour le moment")
                        .font(.subheadline)
                        .foregroundStyle(.white.opacity(0.6))
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(.white.opacity(0.08), in: .rect(cornerRadius: 16))
            }
        }
        .padding()
    }
}

struct EbookRequestWidget: Widget {
    let kind: String = "EbookRequestWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: Provider()) { entry in
            EbookRequestWidgetEntryView(entry: entry)
        }
        .configurationDisplayName("EbookRequest")
        .description("Vos derniers livres prêts à lire et vos demandes en attente.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
    }
}

@main
struct EbookRequestWidgetBundle: WidgetBundle {
    var body: some Widget {
        EbookRequestWidget()
    }
}
