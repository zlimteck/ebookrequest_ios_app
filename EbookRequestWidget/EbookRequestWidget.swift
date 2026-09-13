import WidgetKit
import SwiftUI

struct Provider: TimelineProvider {
    func placeholder(in context: Context) -> SnapshotEntry {
        SnapshotEntry(
            date: Date(),
            snapshot: WidgetSnapshot(
                pendingRequestsCount: 3,
                currentlyReading: .init(title: "Le nom du vent", author: "Patrick Rothfuss", progress: 42),
                updatedAt: Date()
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

private struct SmallWidgetView: View {
    let entry: SnapshotEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Image(systemName: "list.bullet.rectangle.fill")
                .font(.title3)
                .foregroundStyle(entry.theme.brand)
            Spacer()
            Text("\(entry.snapshot.pendingRequestsCount)")
                .font(.system(size: 34, weight: .bold, design: .rounded))
                .foregroundStyle(.white)
            Text(entry.snapshot.pendingRequestsCount > 1 ? "demandes en attente" : "demande en attente")
                .font(.caption2)
                .foregroundStyle(.white.opacity(0.7))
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
                Text("\(entry.snapshot.pendingRequestsCount)")
                    .font(.system(size: 30, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                Text("en attente")
                    .font(.caption2)
                    .foregroundStyle(.white.opacity(0.7))
            }
            .frame(width: 90, alignment: .leading)

            Rectangle()
                .fill(.white.opacity(0.15))
                .frame(width: 1)

            if let reading = entry.snapshot.currentlyReading {
                VStack(alignment: .leading, spacing: 6) {
                    Text("EN COURS DE LECTURE")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(entry.theme.brand)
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
                Text("Aucune lecture en cours")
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
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 8) {
                Image(systemName: "books.vertical.fill")
                    .foregroundStyle(entry.theme.brand)
                Text("EbookRequest")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white)
                Spacer()
            }

            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(entry.snapshot.pendingRequestsCount)")
                        .font(.system(size: 36, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                    Text(entry.snapshot.pendingRequestsCount > 1 ? "demandes en attente" : "demande en attente")
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.7))
                }
                Spacer()
                Image(systemName: "list.bullet.rectangle.fill")
                    .font(.title2)
                    .foregroundStyle(entry.theme.brand)
            }
            .padding(14)
            .background(.white.opacity(0.08), in: .rect(cornerRadius: 16))

            if let reading = entry.snapshot.currentlyReading {
                VStack(alignment: .leading, spacing: 8) {
                    Text("EN COURS DE LECTURE")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(entry.theme.brand)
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
                .frame(maxHeight: .infinity, alignment: .topLeading)
                .background(.white.opacity(0.08), in: .rect(cornerRadius: 16))
            } else {
                VStack(spacing: 8) {
                    Image(systemName: "book.closed")
                        .font(.title)
                        .foregroundStyle(.white.opacity(0.35))
                    Text("Aucune lecture en cours")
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
        .description("Vos demandes en attente et votre lecture en cours.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
    }
}

@main
struct EbookRequestWidgetBundle: WidgetBundle {
    var body: some Widget {
        EbookRequestWidget()
    }
}
