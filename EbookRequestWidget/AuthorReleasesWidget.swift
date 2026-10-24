import WidgetKit
import SwiftUI

/// "Auteurs suivis" widget — the latest 2-3 new releases detected server-side
/// (`authorReleaseCron.js`) for authors the user follows. Separate widget (not another mode of
/// `EbookRequestWidget`) since it has nothing to do with requests/library, and a static
/// configuration (no `WidgetDisplayModeIntent`-style picker) since there's only one thing it
/// could ever show.
private struct AuthorReleasesProvider: TimelineProvider {
    func placeholder(in context: Context) -> AuthorReleasesEntry {
        AuthorReleasesEntry(
            date: Date(),
            releases: [
                .init(id: "1", title: "Le vent se lève", author: "Jack Ryan"),
                .init(id: "2", title: "La dernière aube", author: "Marguerite Dubois"),
            ],
            themeID: "violet"
        )
    }

    func getSnapshot(in context: Context, completion: @escaping (AuthorReleasesEntry) -> Void) {
        completion(currentEntry())
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<AuthorReleasesEntry>) -> Void) {
        // Same reasoning as `Provider.timeline(for:in:)` in `EbookRequestWidget.swift` — the app
        // pushes a fresh snapshot + reload every time `AuthorsView` loads, this is just a safety
        // net for whenever the app hasn't been opened in a while.
        let nextUpdate = Calendar.current.date(byAdding: .minute, value: 30, to: Date()) ?? Date().addingTimeInterval(1800)
        completion(Timeline(entries: [currentEntry()], policy: .after(nextUpdate)))
    }

    private func currentEntry() -> AuthorReleasesEntry {
        let releases = WidgetSharedStore.loadSnapshot()?.recentAuthorReleases ?? []
        let themeID = WidgetSharedStore.defaults.string(forKey: "selectedThemeID") ?? "violet"
        return AuthorReleasesEntry(date: Date(), releases: releases, themeID: themeID)
    }
}

private struct AuthorReleasesEntry: TimelineEntry {
    let date: Date
    let releases: [WidgetSnapshot.AuthorRelease]
    let themeID: String

    var theme: AppThemeOption { AppThemeOption.all.first { $0.id == themeID } ?? .violet }
}

private struct AuthorReleaseRow: View {
    let release: WidgetSnapshot.AuthorRelease
    let theme: AppThemeOption

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "sparkles")
                .font(.caption)
                .foregroundStyle(theme.brand)
            VStack(alignment: .leading, spacing: 1) {
                Text(release.title)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                Text(release.author)
                    .font(.caption2)
                    .foregroundStyle(.white.opacity(0.7))
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
        }
    }
}

private struct AuthorReleasesWidgetEntryView: View {
    @Environment(\.widgetFamily) private var family
    let entry: AuthorReleasesEntry

    private var maxRows: Int { family == .systemSmall ? 2 : 3 }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Image(systemName: "person.2.fill")
                    .font(.caption)
                    .foregroundStyle(entry.theme.brand)
                Text("AUTEURS SUIVIS")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(entry.theme.brand)
            }

            if entry.releases.isEmpty {
                Spacer(minLength: 0)
                Text("Aucune nouvelle sortie pour le moment")
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.6))
                Spacer(minLength: 0)
            } else {
                ForEach(entry.releases.prefix(maxRows)) { release in
                    AuthorReleaseRow(release: release, theme: entry.theme)
                }
                Spacer(minLength: 0)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .padding()
        .widgetURL(URL(string: "ebookrequest://authors"))
        .containerBackground(for: .widget) {
            LinearGradient(
                colors: [entry.theme.backgroundTop, entry.theme.backgroundMid, entry.theme.backgroundBottom],
                startPoint: .top,
                endPoint: .bottom
            )
        }
    }
}

struct AuthorReleasesWidget: Widget {
    let kind: String = "AuthorReleasesWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: AuthorReleasesProvider()) { entry in
            AuthorReleasesWidgetEntryView(entry: entry)
        }
        .configurationDisplayName("Auteurs suivis")
        .description("Les dernières sorties détectées pour les auteurs que vous suivez.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}
