import WidgetKit
import SwiftUI
import AppIntents
import UIKit

struct Provider: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> SnapshotEntry {
        SnapshotEntry(
            date: Date(),
            snapshot: WidgetSnapshot(
                pendingRequestsCount: 3,
                updatedAt: Date(),
                pendingRequests: [
                    .init(id: "p1", title: "Le Trône de fer", author: "George R. R. Martin"),
                    .init(id: "p2", title: "Fondation", author: "Isaac Asimov"),
                ],
                currentlyReadingBooks: [
                    .init(id: "r1", title: "Le nom du vent", author: "Patrick Rothfuss", progress: 42),
                ],
                recentCompleted: [
                    .init(id: "1", title: "Le nom du vent", author: "Patrick Rothfuss", coverFilename: nil),
                    .init(id: "2", title: "Dune", author: "Frank Herbert", coverFilename: nil),
                ]
            ),
            themeID: "violet",
            displayMode: .auto
        )
    }

    func snapshot(for configuration: WidgetDisplayModeIntent, in context: Context) async -> SnapshotEntry {
        currentEntry(mode: configuration.mode)
    }

    func timeline(for configuration: WidgetDisplayModeIntent, in context: Context) async -> Timeline<SnapshotEntry> {
        // The app pushes a fresh snapshot + reload every time Profile loads, so this scheduled
        // refresh is just a safety net for whenever the app hasn't been opened in a while.
        let nextUpdate = Calendar.current.date(byAdding: .minute, value: 30, to: Date()) ?? Date().addingTimeInterval(1800)
        return Timeline(entries: [currentEntry(mode: configuration.mode)], policy: .after(nextUpdate))
    }

    private func currentEntry(mode: WidgetDisplayMode) -> SnapshotEntry {
        let snapshot = WidgetSharedStore.loadSnapshot()
            ?? WidgetSnapshot(pendingRequestsCount: 0, updatedAt: Date())
        let themeID = WidgetSharedStore.defaults.string(forKey: "selectedThemeID") ?? "violet"
        return SnapshotEntry(date: Date(), snapshot: snapshot, themeID: themeID, displayMode: mode)
    }
}

struct SnapshotEntry: TimelineEntry {
    let date: Date
    let snapshot: WidgetSnapshot
    let themeID: String
    var displayMode: WidgetDisplayMode = .auto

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
            case .systemExtraLarge:
                // iPad's extra-large family (landscape only) — existed since iPadOS 15, so no
                // availability guard needed. Reuses the same content layout as the iOS 27 portrait
                // version below: the "pick one section with more room" logic doesn't depend on
                // orientation, just on having more space than Large.
                ExtraLargePortraitWidgetView(entry: entry)
            default:
                // `.systemExtraLargePortrait` (iOS 27+, a new "full page" Home Screen size) isn't
                // a case this `switch` can pattern-match directly on a 26.0 deployment target —
                // compared by value instead, inside its own availability guard, the standard way
                // to react to a newer enum case without raising the whole target's minimum OS.
                if #available(iOS 27.0, *), family == .systemExtraLargePortrait {
                    ExtraLargePortraitWidgetView(entry: entry)
                } else {
                    MediumWidgetView(entry: entry)
                }
            }
        }
        // Falls back to opening Demandes for any tap not already covered by a more specific
        // `Link`/`Button` inside the widget (e.g. the small widget's pending count has no inner
        // tap target of its own) — previously this widget had no `widgetURL` at all, so a tap on
        // the small widget just opened the app to whatever screen it last had open.
        .widgetURL(URL(string: "ebookrequest://requests"))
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

private func readingEntryURL(_ id: String) -> URL {
    URL(string: "ebookrequest://reading/\(id)") ?? URL(string: "ebookrequest://requests")!
}

/// Was specific to `CompletedBook` — generalized to a plain filename so "en attente" and "en
/// cours de lecture" rows can show a real cover too, same as "prêts à lire" already did (there
/// was never a technical reason the other two couldn't, just nothing had populated a filename
/// for them yet — see `WidgetCoverSync`).
private struct CoverView: View {
    let coverFilename: String?
    let theme: AppThemeOption

    var body: some View {
        Group {
            if let filename = coverFilename,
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
        HStack(spacing: 8) {
            // Opens that request's detail in the app — a separate tap target from the checkmark
            // button below, not nested inside it (a `Button` nested in a `Link`, or vice versa,
            // doesn't work reliably in a widget).
            Link(destination: requestURL(book.id)) {
                HStack(spacing: 10) {
                    CoverView(coverFilename: book.coverFilename, theme: theme)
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
            // Marks the book read in place, via `MarkRequestAsReadIntent` — no need to open the
            // app at all for this one action. `.plain` so the whole row doesn't inherit a
            // standard button chrome/tint from this child.
            Button(intent: MarkRequestAsReadIntent(requestId: book.id)) {
                Image(systemName: "checkmark.circle")
                    .font(.title3)
                    .foregroundStyle(theme.brand)
            }
            .buttonStyle(.plain)
        }
    }
}

private struct ReadingRow: View {
    let book: WidgetSnapshot.ReadingBook
    let theme: AppThemeOption
    var coverHeight: CGFloat = 54

    var body: some View {
        // The whole row is one tap target (unlike `CompletedRow`, there's no second action here
        // yet) — opens that book's own Bibliothèque entry, not the generic Demandes screen the
        // widget used to fall back to (no `Link` at all here previously, just static text, so
        // any tap landed on the widget's own `widgetURL` fallback instead).
        Link(destination: readingEntryURL(book.id)) {
            HStack(spacing: 10) {
                CoverView(coverFilename: book.coverFilename, theme: theme)
                    .frame(width: coverHeight * 0.68, height: coverHeight)
                VStack(alignment: .leading, spacing: 4) {
                    Text(book.title)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                    Text(book.author)
                        .font(.caption2)
                        .foregroundStyle(.white.opacity(0.7))
                        .lineLimit(1)
                    ProgressView(value: Double(book.progress), total: 100)
                        .tint(theme.brand)
                }
                Spacer(minLength: 0)
            }
        }
    }
}

private struct PendingRow: View {
    let request: WidgetSnapshot.PendingRequest
    let theme: AppThemeOption
    var coverHeight: CGFloat = 40

    var body: some View {
        Link(destination: requestURL(request.id)) {
            HStack(spacing: 8) {
                CoverView(coverFilename: request.coverFilename, theme: theme)
                    .frame(width: coverHeight * 0.68, height: coverHeight)
                VStack(alignment: .leading, spacing: 1) {
                    Text(request.title)
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                    Text(request.author)
                        .font(.caption2)
                        .foregroundStyle(.white.opacity(0.6))
                        .lineLimit(1)
                }
                Spacer(minLength: 0)
            }
        }
    }
}

/// What the right-hand (medium) / main (large) pane of the widget actually shows, resolved from
/// `SnapshotEntry.displayMode` — `.auto` keeps the original "completed if any, else reading, else
/// empty" behavior; the other three force one section even when it's empty, for someone who
/// configured the widget (long-press → "Modifier le widget") to only ever show one thing.
private enum ResolvedSection {
    case completed([WidgetSnapshot.CompletedBook])
    case reading([WidgetSnapshot.ReadingBook])
    case pendingFocus([WidgetSnapshot.PendingRequest])
    case empty
}

private func resolvedSection(for entry: SnapshotEntry) -> ResolvedSection {
    switch entry.displayMode {
    case .completed:
        if let books = entry.snapshot.recentCompleted, !books.isEmpty { return .completed(books) }
        return .empty
    case .reading:
        if let books = entry.snapshot.currentlyReadingBooks, !books.isEmpty { return .reading(books) }
        return .empty
    case .pending:
        return .pendingFocus(entry.snapshot.pendingRequests ?? [])
    case .auto:
        if let books = entry.snapshot.recentCompleted, !books.isEmpty { return .completed(books) }
        if let reading = entry.snapshot.currentlyReadingBooks, !reading.isEmpty { return .reading(reading) }
        return .empty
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
    /// Centers the number over the (wider) label below it instead of left-aligning both —
    /// left-aligned, the shorter digit sits flush against the text's left edge rather than over
    /// its middle, which reads as misaligned in a narrow, horizontally-centered column.
    var centered = false

    var body: some View {
        VStack(alignment: centered ? .center : .leading, spacing: compact ? 4 : 2) {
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
        VStack(alignment: .center, spacing: 6) {
            Image(systemName: "list.bullet.rectangle.fill")
                .font(.title3)
                .foregroundStyle(entry.theme.brand)
            SectionLabel(text: "DEMANDES", theme: entry.theme)
            // `compact: true` — the full variant's "demandes en attente" doesn't fit this
            // family's width at `.caption2` and was clipping to "demandes en at…". The compact
            // one ("en attente") is exactly what the medium widget already uses for the same
            // reason, in its own narrower left column.
            PendingCount(entry: entry, compact: true, centered: true)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
        .padding()
    }
}

private struct MediumWidgetView: View {
    let entry: SnapshotEntry

    var body: some View {
        HStack(alignment: .top, spacing: 16) {
            VStack(alignment: .center, spacing: 6) {
                Image(systemName: "list.bullet.rectangle.fill")
                    .font(.title3)
                    .foregroundStyle(entry.theme.brand)
                SectionLabel(text: "DEMANDES", theme: entry.theme)
                PendingCount(entry: entry, compact: true, centered: true)
            }
            .frame(width: 90, alignment: .center)

            Rectangle()
                .fill(.white.opacity(0.15))
                .frame(width: 1)

            switch resolvedSection(for: entry) {
            case .completed(let books):
                VStack(alignment: .leading, spacing: 8) {
                    SectionLabel(text: "PRÊTS À LIRE", theme: entry.theme)
                    ForEach(books.prefix(2)) { book in
                        CompletedRow(book: book, theme: entry.theme, coverHeight: 44)
                    }
                    Spacer(minLength: 0)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            case .reading(let books):
                VStack(alignment: .leading, spacing: 6) {
                    SectionLabel(text: "EN COURS DE LECTURE", theme: entry.theme)
                    if let first = books.first {
                        ReadingRow(book: first, theme: entry.theme)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            case .pendingFocus(let pending):
                VStack(alignment: .leading, spacing: 6) {
                    SectionLabel(text: "EN ATTENTE", theme: entry.theme)
                    if pending.isEmpty {
                        Text(entry.snapshot.pendingRequestsCount > 1 ? "\(entry.snapshot.pendingRequestsCount) demandes en cours de traitement" : "\(entry.snapshot.pendingRequestsCount) demande en cours de traitement")
                            .font(.caption)
                            .foregroundStyle(.white.opacity(0.8))
                    } else {
                        ForEach(pending.prefix(2)) { request in
                            PendingRow(request: request, theme: entry.theme)
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            case .empty:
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

            switch resolvedSection(for: entry) {
            case .completed(let books):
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
            case .reading(let books):
                VStack(alignment: .leading, spacing: 10) {
                    SectionLabel(text: "EN COURS DE LECTURE", theme: entry.theme)
                    ForEach(books.prefix(2)) { book in
                        ReadingRow(book: book, theme: entry.theme)
                    }
                    Spacer(minLength: 0)
                }
                .padding(14)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .background(.white.opacity(0.08), in: .rect(cornerRadius: 16))
            case .pendingFocus(let pending):
                if pending.isEmpty {
                    VStack(spacing: 8) {
                        Image(systemName: "clock.fill")
                            .font(.title)
                            .foregroundStyle(entry.theme.brand.opacity(0.8))
                        Text(entry.snapshot.pendingRequestsCount > 1 ? "\(entry.snapshot.pendingRequestsCount) demandes en cours de traitement" : "\(entry.snapshot.pendingRequestsCount) demande en cours de traitement")
                            .font(.subheadline)
                            .foregroundStyle(.white.opacity(0.8))
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(.white.opacity(0.08), in: .rect(cornerRadius: 16))
                } else {
                    VStack(alignment: .leading, spacing: 8) {
                        SectionLabel(text: "EN ATTENTE", theme: entry.theme)
                        ForEach(pending.prefix(3)) { request in
                            PendingRow(request: request, theme: entry.theme)
                        }
                        Spacer(minLength: 0)
                    }
                    .padding(14)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                    .background(.white.opacity(0.08), in: .rect(cornerRadius: 16))
                }
            case .empty:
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

/// `.systemExtraLargePortrait` (iOS 27+) — a whole-page Home Screen widget, genuinely more room
/// than `LargeWidgetView` has. Rather than reuse `resolvedSection`'s "pick exactly one section"
/// logic (built for the cramped medium/large sizes), this shows pending count, completed books
/// (more of them) AND currently-reading progress together whenever each is actually available —
/// a forced `displayMode` still narrows it to one section, same as the other sizes, for someone
/// who wants this instance focused on a single thing despite the space.
/// Even on the whole-page family there's no scrolling in a widget — stacking the pending/
/// reading/completed sections unconstrained (the first version of this view) could render taller
/// than the actual canvas and get clipped mid-row. Fixed the same way `MediumWidgetView`/
/// `LargeWidgetView` already avoid it: exactly one section at a time via `resolvedSection(for:)`,
/// just with bigger prefixes since this size has more room than they do.
private struct ExtraLargePortraitWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: SnapshotEntry

    /// `.systemExtraLarge` (iPad) is wide and short, the opposite aspect ratio of
    /// `.systemExtraLargePortrait` (iPhone, tall and narrow) this view was first built for —
    /// stacking the header/count card above the section (fine in portrait) left the section a
    /// short, squashed strip on iPad. On iPad, put them side by side instead so the section gets
    /// the full height of the widget.
    private var isLandscape: Bool { family == .systemExtraLarge }

    var body: some View {
        if isLandscape {
            HStack(alignment: .top, spacing: 16) {
                compactHeader
                    .frame(width: 100, alignment: .leading)

                Rectangle()
                    .fill(.white.opacity(0.15))
                    .frame(width: 1)
                    .frame(maxHeight: .infinity)

                section
            }
            .padding()
        } else {
            VStack(alignment: .leading, spacing: 14) {
                header
                section
            }
            .padding()
        }
    }

    /// Full-width card header, used only on the iPhone portrait layout — matches the original
    /// design. The iPad landscape layout uses `compactHeader` instead (see below).
    private var header: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 8) {
                Image(systemName: "books.vertical.fill")
                    .font(.title2)
                    .foregroundStyle(entry.theme.brand)
                Text("EbookRequest")
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(.white)
                Spacer()
            }

            HStack {
                PendingCount(entry: entry)
                Spacer()
                Image(systemName: "list.bullet.rectangle.fill")
                    .font(.title)
                    .foregroundStyle(entry.theme.brand)
            }
            .padding(14)
            .background(.white.opacity(0.08), in: .rect(cornerRadius: 18))
        }
    }

    /// Narrow sidebar used on iPad (same proportions as `MediumWidgetView`'s own left column,
    /// scaled up) — a boxed card with a fixed height left a lot of dead space below it on the
    /// much taller iPad slot, so this just stacks icon/title/count directly, vertically centered.
    private var compactHeader: some View {
        VStack(alignment: .center, spacing: 10) {
            Image(systemName: "books.vertical.fill")
                .font(.title2)
                .foregroundStyle(entry.theme.brand)
            Text("EbookRequest")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            Spacer(minLength: 8)
            SectionLabel(text: "DEMANDES", theme: entry.theme)
            PendingCount(entry: entry, compact: true, centered: true)
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    private var section: some View {
        Group {
            switch resolvedSection(for: entry) {
            case .completed(let books):
                VStack(alignment: .leading, spacing: 10) {
                    SectionLabel(text: "PRÊTS À LIRE", theme: entry.theme)
                    sectionGrid {
                        ForEach(books.prefix(isLandscape ? 8 : 5)) { book in
                            CompletedRow(book: book, theme: entry.theme, coverHeight: 56)
                        }
                    }
                }
                .padding(14)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .background(.white.opacity(0.08), in: .rect(cornerRadius: 18))
            case .reading(let books):
                VStack(alignment: .leading, spacing: 14) {
                    SectionLabel(text: "EN COURS DE LECTURE", theme: entry.theme)
                    sectionGrid {
                        ForEach(books.prefix(isLandscape ? 6 : 4)) { book in
                            ReadingRow(book: book, theme: entry.theme)
                        }
                    }
                }
                .padding(14)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .background(.white.opacity(0.08), in: .rect(cornerRadius: 18))
            case .pendingFocus(let pending):
                if pending.isEmpty {
                    VStack(spacing: 10) {
                        Image(systemName: "clock.fill")
                            .font(.largeTitle)
                            .foregroundStyle(entry.theme.brand.opacity(0.8))
                        Text(entry.snapshot.pendingRequestsCount > 1 ? "\(entry.snapshot.pendingRequestsCount) demandes en cours de traitement" : "\(entry.snapshot.pendingRequestsCount) demande en cours de traitement")
                            .font(.subheadline)
                            .foregroundStyle(.white.opacity(0.8))
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    VStack(alignment: .leading, spacing: 10) {
                        SectionLabel(text: "EN ATTENTE", theme: entry.theme)
                        sectionGrid {
                            ForEach(pending.prefix(isLandscape ? 10 : 6)) { request in
                                PendingRow(request: request, theme: entry.theme)
                            }
                        }
                    }
                    .padding(14)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                    .background(.white.opacity(0.08), in: .rect(cornerRadius: 18))
                }
            case .empty:
                VStack(spacing: 10) {
                    Image(systemName: "book.closed")
                        .font(.largeTitle)
                        .foregroundStyle(.white.opacity(0.35))
                    Text("Aucun livre prêt pour le moment")
                        .font(.subheadline)
                        .foregroundStyle(.white.opacity(0.6))
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
    }

    /// iPad landscape has enough width for two columns of rows instead of one long single-file
    /// list with gaps between short rows — iPhone portrait stays a plain single column.
    @ViewBuilder
    private func sectionGrid<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        if isLandscape {
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 16), GridItem(.flexible())], alignment: .leading, spacing: 10) {
                content()
            }
        } else {
            VStack(alignment: .leading, spacing: 10) {
                content()
            }
        }
    }
}

/// Built once, not inline in `supportedFamilies(...)`. `.systemExtraLarge` (iPad, landscape only)
/// has existed since iPadOS 15, so it's always included. `.systemExtraLargePortrait` (iPhone,
/// iOS 27+) only exists from iOS 27, so including it has to go through its own availability check
/// rather than a bare array literal (which would need the whole file's deployment target raised
/// to 27 otherwise) — without this, iPad showed the XL slot greyed out since no XL family was
/// ever declared for it.
private var supportedWidgetFamilies: [WidgetFamily] {
    var families: [WidgetFamily] = [.systemSmall, .systemMedium, .systemLarge, .systemExtraLarge]
    if #available(iOS 27.0, *) {
        families.append(.systemExtraLargePortrait)
    }
    return families
}

struct EbookRequestWidget: Widget {
    let kind: String = "EbookRequestWidget"

    var body: some WidgetConfiguration {
        // `AppIntentConfiguration`, not `StaticConfiguration` — lets someone long-press →
        // "Modifier le widget" and pick what this instance focuses on (`WidgetDisplayModeIntent`),
        // instead of the app always deciding for them. An already-placed widget gets the
        // `.auto` default automatically, so this is not a breaking change for existing users.
        AppIntentConfiguration(kind: kind, intent: WidgetDisplayModeIntent.self, provider: Provider()) { entry in
            EbookRequestWidgetEntryView(entry: entry)
        }
        .configurationDisplayName("EbookRequest")
        .description("Vos derniers livres prêts à lire et vos demandes en attente.")
        .supportedFamilies(supportedWidgetFamilies)
    }
}

@main
struct EbookRequestWidgetBundle: WidgetBundle {
    var body: some Widget {
        EbookRequestWidget()
        AuthorReleasesWidget()
    }
}
