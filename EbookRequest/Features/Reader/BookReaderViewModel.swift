import Foundation
import UIKit
import Observation
import ReadiumShared
import ReadiumStreamer
import ReadiumNavigator

/// Which concrete Readium navigator is rendering the publication. CBZ/CBR go through the same
/// `EPUBNavigatorViewController` as EPUB — Readium's own toolkit deprecated the dedicated
/// `CBZNavigatorViewController` in favor of this ("Open a CBZ publication with
/// EPUBNavigatorViewController"), since a comic archive parses into the same kind of
/// fixed-layout reading order the EPUB navigator already knows how to render. PDF is a genuinely
/// different rendering pipeline (PDFKit-backed), hence its own case.
enum BookNavigatorKind {
    case epub(EPUBNavigatorViewController)
    case pdf(PDFNavigatorViewController)

    var viewController: UIViewController {
        switch self {
        case .epub(let vc): return vc
        case .pdf(let vc): return vc
        }
    }

    var navigator: Navigator {
        switch self {
        case .epub(let vc): return vc
        case .pdf(let vc): return vc
        }
    }

    /// Reading-preference customization (theme, font size, line height, justification…) only
    /// applies to reflowable/comic content rendered as HTML — a PDF page is a fixed rendered
    /// image, `PDFPreferences` has no equivalent settings.
    var supportsReadingPreferences: Bool {
        if case .epub = self { return true }
        return false
    }
}

/// Persisted app-wide (not per-book) — someone who bumps the font size or switches to dark theme
/// expects that to stick for the next book too, same as any other reader app. `Theme`/`FontFamily`
/// are both already `Codable` (Readium's own types), so this rides along as plain `Codable` JSON.
struct ReaderPreferences: Codable, Equatable {
    var theme: Theme = .light
    /// A fraction, 1.0 = 100% = the publisher's own base size.
    var fontSize: Double = 1.0
    var lineHeight: Double = 1.2
    var justify: Bool = false
    /// `nil` = publisher's own typeface.
    var fontFamily: FontFamily?
    /// Continuous vertical scrolling instead of Readium's synthetic (paginated) layout.
    var scroll: Bool = false
    /// Factor applied to Readium's own horizontal margins; 1.0 = publisher default.
    var pageMargins: Double = 1.0
    /// 0...1, 0 = publisher default spacing.
    var wordSpacing: Double = 0
    /// 0...1, 0 = publisher default spacing.
    var letterSpacing: Double = 0

    static let fontSizeRange = 0.6...2.5
    static let fontSizeStep = 0.1
    static let lineHeightRange = 1.0...2.2
    static let lineHeightStep = 0.1
    // Readium's own supported range for `pageMargins` is 0...4, but anything past ~3 leaves
    // almost no text visible per screen — narrowed to what's actually usable.
    static let pageMarginsRange = 0.5...3.0
    static let pageMarginsStep = 0.3
    static let spacingRange = 0.0...1.0
    static let spacingStep = 0.1
    /// The theme (and the scroll/pagination mode, a layout choice rather than a text-styling
    /// one) are deliberately left untouched by "Réinitialiser" — someone who switched to dark
    /// theme or to scroll mode almost certainly wants to stay there, they were customizing text
    /// layout, not asking to leave the theme or page mode they're reading under.
    mutating func resetTextSettings() {
        fontSize = ReaderPreferences().fontSize
        lineHeight = ReaderPreferences().lineHeight
        justify = ReaderPreferences().justify
        fontFamily = ReaderPreferences().fontFamily
        pageMargins = ReaderPreferences().pageMargins
        wordSpacing = ReaderPreferences().wordSpacing
        letterSpacing = ReaderPreferences().letterSpacing
    }

    /// `publisherStyles: false` unconditionally — Readium's own docs note several of these
    /// settings (font size, line height, justification…) only take effect once the publisher's
    /// original CSS stops overriding them. Matches what every other reader app does once a
    /// person starts customizing at all.
    var epubPreferences: EPUBPreferences {
        EPUBPreferences(
            fontFamily: fontFamily,
            fontSize: fontSize,
            letterSpacing: letterSpacing,
            lineHeight: lineHeight,
            pageMargins: pageMargins,
            publisherStyles: false,
            scroll: scroll,
            textAlign: justify ? .justify : nil,
            theme: theme,
            wordSpacing: wordSpacing
        )
    }

    private static let defaultsKey = "bookReader.preferences"

    static func restored() -> ReaderPreferences {
        guard
            let data = UserDefaults.standard.data(forKey: defaultsKey),
            let decoded = try? JSONDecoder().decode(ReaderPreferences.self, from: data)
        else {
            return ReaderPreferences()
        }
        return decoded
    }

    func persist() {
        guard let data = try? JSONEncoder().encode(self) else { return }
        UserDefaults.standard.set(data, forKey: Self.defaultsKey)
    }
}

/// A manually placed marker at a precise location, distinct from the automatic resume position
/// (`BookReaderViewModel.loadSavedLocation()`) — that one is silently overwritten on every page
/// turn, this one only by the person themselves, via `BookReaderViewModel.toggleBookmark()`.
struct Bookmark: Codable, Identifiable, Equatable {
    let id: UUID
    let locatorJSON: String
    let label: String
    let createdAt: Date

    var locator: Locator? { BookReaderViewModel.decodeLocator(fromJSON: locatorJSON) }
}

/// Opens a local book file (already downloaded by `BookDownloadViewModel`, sitting in
/// `DownloadsCache`) with the Readium toolkit and builds the navigator that renders it — EPUB,
/// CBZ/CBR (comics) and PDF. Resume-position, table of contents and reading preferences
/// (theme/font size/line height/justification) are wired; no bookmarks/highlights yet.
@MainActor
@Observable
final class BookReaderViewModel: EPUBNavigatorDelegate, PDFNavigatorDelegate {
    enum State {
        case loading
        case ready(Publication, BookNavigatorKind)
        case failed(String)
    }

    private(set) var state: State = .loading
    /// Toggled by the toolbar button and by tapping the page itself (the latter registered as a
    /// Readium tap observer below, the same "tap to show/hide chrome" convention as Apple Livres)
    /// — there's no button to turn it back off once the toolbar is hidden, on purpose.
    var isImmersive = false
    private(set) var preferences = ReaderPreferences.restored()
    /// Updated on every `locationDidChange`, cheap local state — unlike the `Locator` persistence
    /// below this isn't debounced, since it's read once by the caller when the reader closes
    /// (see `BookReaderView`'s `onProgressUpdate`), not written to disk continuously.
    private(set) var currentProgressPercent: Int?
    /// Used only to highlight the current chapter in the table-of-contents sheet — see
    /// `isCurrentChapter(_:)`.
    private(set) var currentLocator: Locator?

    /// Total discrete positions in the publication (Readium's own "page" concept — one per
    /// `PositionsService` entry, not the same thing as `locator.locations.totalProgression`'s
    /// resource count). Computed once in `load()` via `Publication.positions()`; `nil` while
    /// loading or when Readium couldn't compute positions for this publication (shown as
    /// "page X" without a total rather than hiding the label entirely).
    private(set) var totalPageCount: Int?

    /// One `Locator` per Readium position, in reading order — the same list `totalPageCount`
    /// is the count of. Kept (not just the count) so `pagesLeftInChapter` can find exactly
    /// where the *next* chapter starts, since a `Link.href` by itself carries no position.
    private var positionsList: [Locator] = []

    /// "Page X/Y" for the toolbar, or "Page X" alone when `totalPageCount` isn't available yet
    /// — `nil` only when there's no position at all to show (e.g. before the first
    /// `locationDidChange`).
    var currentPageLabel: String? {
        guard let position = currentLocator?.locations.position else { return nil }
        guard let totalPageCount else { return "Page \(position)" }
        return "Page \(position)/\(totalPageCount)"
    }

    /// `currentLocator` serialized the same way `scheduleLocationSave`/`loadSavedLocation`
    /// (de)serialize the local one — read once by the caller when the reader closes, same
    /// "commit on close" point as `currentProgressPercent`, so it can be pushed to
    /// `ReadingEntry.epubLocation` (`PUT /api/reading/:id`) for cross-device resume.
    var currentLocatorJSON: String? {
        currentLocator.flatMap { try? JSONSerialization.data(withJSONObject: $0.jsonValue.any) }
            .flatMap { String(data: $0, encoding: .utf8) }
    }

    private let fileURL: URL
    private var lastLocationSaveTask: Task<Void, Never>?

    /// Keyed by the request id, not the local file path — the path looked stable at first (same
    /// request → same `BookDownloadViewModel.destinationURL`), but a book removed from
    /// "Téléchargements" and re-downloaded loses its saved position that way regardless, since
    /// the *file* is gone even if the path string would come back identical. The request id
    /// survives that (and any other) local-cache churn, it's server-side and permanent.
    private let bookId: String
    private var locationDefaultsKey: String { "bookReader.lastLocation.\(bookId)" }
    private var bookmarksDefaultsKey: String { "bookReader.bookmarks.\(bookId)" }

    /// Manually placed markers for this book, most recent first — see `Bookmark`.
    private(set) var bookmarks: [Bookmark] = []

    /// In-book full-text search results for the current query — see `search(_:)`. Empty both
    /// before any search and when a search found nothing; `isSearching` is what distinguishes
    /// "no results yet" from "still looking".
    private(set) var searchResults: [Locator] = []
    private(set) var isSearching = false
    private var searchTask: Task<Void, Never>?

    /// Not every publication supports full-text search (fixed-layout comics, for instance) —
    /// gates whether the reader even offers the search button.
    var isSearchable: Bool {
        guard case .ready(let publication, _) = state else { return false }
        return publication.isSearchable
    }

    /// `ReadingEntry.epubLocation` as of when the reader opened — the server's last-committed
    /// position, from whichever device closed the reader most recently. Preferred over the local
    /// `UserDefaults` one in `loadSavedLocation()` so switching devices resumes at the right spot
    /// instead of silently restarting from the beginning (previously this field existed on the
    /// model/server but nothing in the app ever read or wrote it).
    private let remoteLocatorJSON: String?

    /// The file's own extension, not the sniffed media type — "MOBI"/"CBR" reads clearly in an
    /// error message, "application/x-mobipocket-ebook" doesn't. Reliable since `relocate(...)` in
    /// `BookDownloadViewModel` names the local file after the server's real `Content-Disposition`
    /// extension, not a guess.
    private var formatDisplayName: String {
        let ext = fileURL.pathExtension
        return ext.isEmpty ? "Ce format" : ext.uppercased()
    }

    init(fileURL: URL, bookId: String, remoteLocatorJSON: String? = nil) {
        self.fileURL = fileURL
        self.bookId = bookId
        // Empty string decodes as "no saved position" server-side (`ReadingList.epubLocation`
        // defaults to `""`, never `null`) — normalize that to `nil` here rather than at every
        // call site.
        self.remoteLocatorJSON = (remoteLocatorJSON?.isEmpty ?? true) ? nil : remoteLocatorJSON
        if let data = UserDefaults.standard.data(forKey: "bookReader.bookmarks.\(bookId)"),
           let decoded = try? JSONDecoder().decode([Bookmark].self, from: data) {
            bookmarks = decoded
        }
    }

    /// Navigates to an arbitrary `Locator` — used by both the bookmarks list and search results,
    /// neither of which is a `Link` in the table of contents (`jumpToChapter`'s own case).
    func go(to locator: Locator) {
        guard case .ready(_, let kind) = state else { return }
        Task { await kind.navigator.go(to: locator) }
    }

    /// Whether `currentLocator`'s exact position already has a bookmark — same identity check
    /// `toggleBookmark()` uses to decide add vs. remove.
    var isCurrentLocationBookmarked: Bool {
        guard let currentLocator else { return false }
        return bookmarks.contains { isSameLocation($0.locator, currentLocator) }
    }

    /// Two locators are "the same bookmark" when they share an href and Readium position — close
    /// enough for a manual marker; a `Locator`'s own `Hashable` conformance is stricter (every
    /// field, including volatile text context) and would make the same reading position compare
    /// unequal to itself across two separate `locationDidChange` calls.
    private func isSameLocation(_ a: Locator?, _ b: Locator?) -> Bool {
        guard let a, let b else { return false }
        return a.href.isEquivalentTo(b.href) && a.locations.position == b.locations.position
    }

    /// Adds a bookmark at the current location, or removes it if one is already there — the
    /// toolbar button has no separate "remove" state, it just toggles.
    func toggleBookmark() {
        guard let currentLocator else { return }
        if let index = bookmarks.firstIndex(where: { isSameLocation($0.locator, currentLocator) }) {
            bookmarks.remove(at: index)
        } else {
            guard let json = Self.encodeLocatorJSON(currentLocator) else { return }
            let label = currentLocator.title ?? currentPageLabel ?? "Signet"
            bookmarks.insert(Bookmark(id: UUID(), locatorJSON: json, label: label, createdAt: Date()), at: 0)
        }
        persistBookmarks()
    }

    func removeBookmark(_ bookmark: Bookmark) {
        bookmarks.removeAll { $0.id == bookmark.id }
        persistBookmarks()
    }

    private func persistBookmarks() {
        guard let data = try? JSONEncoder().encode(bookmarks) else { return }
        UserDefaults.standard.set(data, forKey: bookmarksDefaultsKey)
    }

    /// Starts (or restarts, cancelling any search still in flight) a full-text search through the
    /// whole publication. Readium's `SearchIterator` only yields one page of results at a time —
    /// `forEach` drains every page, since the in-book search sheet shows one flat list rather than
    /// paginating itself.
    /// Wraps a non-`Sendable` value for the single controlled handoff needed to call into
    /// Readium's `SearchService` (a nonisolated async API) from this `@MainActor` view model —
    /// safe here specifically because nothing else ever touches the wrapped `Publication`
    /// concurrently: it's only ever read from the main actor, before and after this one hop.
    private struct UncheckedSendableBox<Value>: @unchecked Sendable {
        let value: Value
    }

    /// Runs entirely off the main actor (nonisolated), so every further await on the
    /// non-`Sendable` `SearchIterator` stays within the same isolation domain — only the
    /// `Publication` going in (boxed) and the `[Locator]` coming out (`Locator` is itself
    /// `Sendable`) actually cross an actor boundary.
    private nonisolated static func collectSearchResults(
        _ publicationBox: UncheckedSendableBox<Publication>, query: String
    ) async -> [Locator] {
        guard case .success(let iterator) = await publicationBox.value.search(query: query) else { return [] }
        var results: [Locator] = []
        _ = await iterator.forEach { collection in results.append(contentsOf: collection.locators) }
        return results
    }

    func search(_ query: String) {
        searchTask?.cancel()
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            searchResults = []
            isSearching = false
            return
        }
        guard case .ready(let publication, _) = state else { return }
        searchTask = Task {
            isSearching = true
            defer { isSearching = false }
            let results = await Self.collectSearchResults(UncheckedSendableBox(value: publication), query: trimmed)
            if !Task.isCancelled { searchResults = results }
        }
    }

    func clearSearch() {
        searchTask?.cancel()
        searchResults = []
        isSearching = false
    }

    /// Table of contents, flattened depth-first with each link's nesting depth attached — used
    /// to indent rows in the TOC sheet without the view needing to walk the tree itself. Fetched
    /// once in `load()` (`Publication.tableOfContents()` is async — unlike `Manifest`'s own
    /// synchronous property of the same name, `Publication` can need to read a resource for it,
    /// e.g. parsing an EPUB2 NCX file). Empty for a publication that doesn't declare one (some
    /// CBZ files, for instance).
    private(set) var tableOfContents: [(depth: Int, link: Link)] = []

    private static func flattenedTableOfContents(_ links: [Link]) -> [(depth: Int, link: Link)] {
        var result: [(Int, Link)] = []
        func walk(_ links: [Link], depth: Int) {
            for link in links {
                result.append((depth, link))
                walk(link.children, depth: depth + 1)
            }
        }
        walk(links, depth: 0)
        return result
    }

    func jumpToChapter(_ link: Link) {
        guard case .ready(_, let kind) = state else { return }
        Task { await kind.navigator.go(to: link) }
    }

    /// A chapter's `href` rarely matches `currentLocator.href` exactly once you're mid-chapter
    /// (fragments/sub-resources), so this also matches when the current location is nested
    /// *under* the chapter's own path — the same "closest ancestor" approach a native Books-style
    /// TOC highlight uses.
    func isCurrentChapter(_ link: Link) -> Bool {
        guard let currentHref = currentLocator?.href.string else { return false }
        return currentHref == link.href || currentHref.hasPrefix(link.href)
    }

    /// Pages left until the end of the current chapter — the next table-of-contents entry's
    /// start position, or the end of the book for the last chapter. A Books-app-style "X pages
    /// left in this chapter" hint, distinct from `currentPageLabel`'s whole-book "page X/Y".
    /// Needs `positionsList` (one `Locator` per Readium position) to find where the *next*
    /// chapter actually starts, since a TOC link's `href` doesn't carry a position by itself.
    var pagesLeftInChapter: Int? {
        guard let currentHref = currentLocator?.href.string,
              let currentPosition = currentLocator?.locations.position,
              let totalPageCount,
              !tableOfContents.isEmpty, !positionsList.isEmpty
        else { return nil }

        // Same "closest ancestor" match as `isCurrentChapter`, but the *last* matching entry —
        // the most specific (deepest-nested, furthest-along) chapter containing the current
        // location, in case an earlier, shallower entry's href also happens to prefix-match.
        guard let currentChapterIndex = tableOfContents.lastIndex(where: { entry in
            currentHref == entry.link.href || currentHref.hasPrefix(entry.link.href)
        }) else { return nil }

        guard currentChapterIndex + 1 < tableOfContents.count else {
            return max(0, totalPageCount - currentPosition)
        }
        let nextChapterHref = tableOfContents[currentChapterIndex + 1].link.href
        guard let nextChapterPosition = positionsList.first(where: { $0.href.string == nextChapterHref })?.locations.position
        else { return nil }
        return max(0, nextChapterPosition - currentPosition)
    }

    func updatePreferences(_ transform: (inout ReaderPreferences) -> Void) {
        transform(&preferences)
        preferences.persist()
        applyPreferences()
    }

    private func applyPreferences() {
        guard case .ready(_, let kind) = state, case .epub(let navigator) = kind else { return }
        navigator.submitPreferences(preferences.epubPreferences)
    }

    func navigator(_ navigator: Navigator, locationDidChange locator: Locator) {
        currentLocator = locator
        currentProgressPercent = computeProgressPercent(for: locator)
        scheduleLocationSave(locator)
    }

    /// Readium's weighted `totalProgression` can cap below 1.0 even on the very last page/chapter
    /// of a book — two distinct root causes, found by reading Readium's own
    /// `EPUBPositionsService` source (`totalProgression = (position - 1) / totalPageCount`,
    /// 1-indexed):
    /// 1. **Fixed-layout (CBZ/comics/manga)**: "a fixed-layout resource always has a single
    ///    position" (Readium's own comment) — one page = one absolute position, no sub-position.
    ///    On the very last page, `position == totalPageCount`, so `totalProgression` is
    ///    *mathematically* `(totalPageCount - 1) / totalPageCount` — a 50-page comic caps at
    ///    49/50 = 98%, and can never reach 100% by this formula, confirmed exactly by two
    ///    separate user reports (98% and 99% depending on page count). Fix: compare the absolute
    ///    `position` directly to the total page count (`publication.readingOrder.count` — true
    ///    for fixed-layout specifically, since each resource there is exactly one position) and
    ///    treat the last position itself as 100%, bypassing the fraction entirely.
    /// 2. **Reflowable EPUB**: no such hard cap, but can still read ~99% on the last page of the
    ///    last chapter for softer reasons (resource-weighting rounding). Fix: once on the book's
    ///    last reading-order resource, treat a near-complete within-resource `progression` as done.
    /// "Marquer comme lu" has always been a manual action regardless of this number, but a reader
    /// reasonably expects 100% once there's genuinely nothing left to read.
    private func computeProgressPercent(for locator: Locator) -> Int? {
        guard let totalProgression = locator.locations.totalProgression else { return nil }
        if case .ready(let publication, _) = state {
            if let position = locator.locations.position, position == publication.readingOrder.count {
                return 100
            }
            if let lastLink = publication.readingOrder.last,
               // Comparing the raw strings directly is fragile — `Link.href` is the
               // publication's legacy/raw HREF (can contain unescaped spaces, a relative path
               // without leading `/`, etc.), while `Locator.href` is already a normalized
               // `AnyURL` — they can refer to the same resource and still fail a plain string
               // `==`. Parse both through the same normalization instead.
               let lastURL = AnyURL(legacyHREF: lastLink.href),
               locator.href.isEquivalentTo(lastURL),
               let withinResourceProgression = locator.locations.progression,
               withinResourceProgression >= 0.99 {
                return 100
            }
        }
        return Int((totalProgression * 100).rounded())
    }

    // No default implementation exists for this one (unlike `locationDidChange`) — nothing to
    // show yet for a rendering error mid-read; the initial load already has its own dedicated
    // `.failed` state and error UI.
    func navigator(_ navigator: Navigator, presentError error: NavigatorError) {}

    /// Debounced the same way as `ReadingLibraryDetailViewModel.scheduleNotesCommit` — this fires
    /// on every scroll/page turn in a reflowable EPUB, far too often to write to `UserDefaults`
    /// synchronously on each one.
    private func scheduleLocationSave(_ locator: Locator) {
        lastLocationSaveTask?.cancel()
        lastLocationSaveTask = Task {
            try? await Task.sleep(for: .milliseconds(800))
            guard !Task.isCancelled else { return }
            guard let data = try? JSONSerialization.data(withJSONObject: locator.jsonValue.any) else { return }
            UserDefaults.standard.set(data, forKey: locationDefaultsKey)
        }
    }

    /// Prefers the server's locator (`remoteLocatorJSON`, the position committed by whichever
    /// device closed the reader last) over this device's own local cache — the local one only
    /// still matters as a fallback when the server has nothing (new entry, or this device read
    /// further than it managed to sync before this launch).
    private func loadSavedLocation() -> Locator? {
        if let remoteLocatorJSON, let data = remoteLocatorJSON.data(using: .utf8),
           let any = try? JSONSerialization.jsonObject(with: data),
           let jsonValue = JSONValue(any),
           let locator = try? Locator(json: jsonValue) {
            return locator
        }
        guard
            let data = UserDefaults.standard.data(forKey: locationDefaultsKey),
            let any = try? JSONSerialization.jsonObject(with: data),
            let jsonValue = JSONValue(any),
            let locator = try? Locator(json: jsonValue)
        else {
            return nil
        }
        return locator
    }

    /// Same JSON shape used everywhere a `Locator` is persisted in this view model
    /// (`currentLocatorJSON`, `scheduleLocationSave`, `Bookmark`) — a locator's own
    /// `JSONSerialization`-compatible dictionary, round-tripped through `JSONValue`.
    nonisolated static func decodeLocator(fromJSON string: String) -> Locator? {
        guard
            let data = string.data(using: .utf8),
            let any = try? JSONSerialization.jsonObject(with: data),
            let jsonValue = JSONValue(any)
        else { return nil }
        return try? Locator(json: jsonValue)
    }

    nonisolated static func encodeLocatorJSON(_ locator: Locator) -> String? {
        guard let data = try? JSONSerialization.data(withJSONObject: locator.jsonValue.any) else { return nil }
        return String(data: data, encoding: .utf8)
    }

    func load() async {
        guard let readiumURL = FileURL(url: fileURL) else {
            state = .failed("Fichier introuvable.")
            return
        }

        let httpClient = DefaultHTTPClient()
        let assetRetriever = AssetRetriever(httpClient: httpClient)
        let publicationOpener = PublicationOpener(
            parser: DefaultPublicationParser(
                httpClient: httpClient,
                assetRetriever: assetRetriever,
                pdfFactory: DefaultPDFDocumentFactory()
            )
        )

        switch await assetRetriever.retrieve(url: readiumURL) {
        case .failure(let error):
            state = .failed("Impossible de lire ce fichier : \(error.localizedDescription)")

        case .success(let asset):
            // The downloaded file's extension is only ever a guess (`BookDownloadButton` falls
            // back to ".epub" whenever the request's declared format is unknown, which is the
            // common case coming from Bibliothèque) — it's not proof the content actually is one.
            // Checking the sniffed format here, before attempting to build a navigator, turns
            // what would otherwise be a cryptic Readium parsing error into a clear message.
            guard asset.format.conformsToAny(.epub, .informalComic, .pdf) else {
                state = .failed("\(formatDisplayName) n'est pas compatible avec le lecteur EbookRequest. Utilise « Ouvrir » pour l'envoyer vers une autre application.")
                return
            }
            let isPDF = asset.format.conformsTo(.pdf)

            // `allowUserInteraction: false` — we never expect a DRM prompt (our books are plain
            // files, no LCP), so there's nothing to interact with.
            switch await publicationOpener.open(asset: asset, allowUserInteraction: false) {
            case .failure(let error):
                // The format check above trusts the sniffer, which can itself trust a misleading
                // extension (see the comment above) over the file's real content — a mislabeled
                // file can slip past that check and only fail here, once Readium actually tries
                // to parse a manifest that isn't there. The underlying `PublicationOpenError` is
                // shown in parentheses too, since "not actionable for the user" turned out to
                // also mean "not diagnosable by us either" the first time this fired.
                state = .failed("\(formatDisplayName) n'est pas compatible avec le lecteur EbookRequest (\(error)). Utilise « Ouvrir » pour l'envoyer vers une autre application.")

            case .success(let publication):
                if let links = try? await publication.tableOfContents().get() {
                    tableOfContents = Self.flattenedTableOfContents(links)
                }
                if let positions = try? await publication.positions().get(), !positions.isEmpty {
                    totalPageCount = positions.count
                    positionsList = positions
                }
                do {
                    // A saved `Locator` from a previous session can point at an href that no
                    // longer resolves in *this* publication instance — passing it straight to
                    // `initialLocation` left the navigator stuck forever trying to load content
                    // that doesn't exist (looked like an infinite spinner, not a thrown error).
                    // Only trust it once it's confirmed to still exist in this publication.
                    let savedLocation = loadSavedLocation().flatMap { locator in
                        publication.linkWithHREF(locator.href) != nil ? locator : nil
                    }
                    currentLocator = savedLocation
                    let kind: BookNavigatorKind
                    if isPDF {
                        let navigator = try PDFNavigatorViewController(
                            publication: publication, initialLocation: savedLocation, delegate: self
                        )
                        navigator.addObserver(.tap { [weak self] _ in
                            self?.isImmersive.toggle()
                            return true
                        })
                        kind = .pdf(navigator)
                    } else {
                        var config = EPUBNavigatorViewController.Configuration()
                        config.preferences = preferences.epubPreferences
                        let navigator = try EPUBNavigatorViewController(
                            publication: publication, initialLocation: savedLocation, config: config
                        )
                        navigator.delegate = self
                        navigator.addObserver(.tap { [weak self] _ in
                            self?.isImmersive.toggle()
                            return true
                        })
                        kind = .epub(navigator)
                    }
                    state = .ready(publication, kind)
                } catch {
                    state = .failed("Impossible d'afficher ce livre : \(error.localizedDescription)")
                }
            }
        }
    }
}
