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

    static let fontSizeRange = 0.6...2.5
    static let fontSizeStep = 0.1
    static let lineHeightRange = 1.0...2.2
    static let lineHeightStep = 0.1
    /// The theme (and the scroll/pagination mode, a layout choice rather than a text-styling
    /// one) are deliberately left untouched by "Réinitialiser" — someone who switched to dark
    /// theme or to scroll mode almost certainly wants to stay there, they were customizing text
    /// layout, not asking to leave the theme or page mode they're reading under.
    mutating func resetTextSettings() {
        fontSize = ReaderPreferences().fontSize
        lineHeight = ReaderPreferences().lineHeight
        justify = ReaderPreferences().justify
        fontFamily = ReaderPreferences().fontFamily
    }

    /// `publisherStyles: false` unconditionally — Readium's own docs note several of these
    /// settings (font size, line height, justification…) only take effect once the publisher's
    /// original CSS stops overriding them. Matches what every other reader app does once a
    /// person starts customizing at all.
    var epubPreferences: EPUBPreferences {
        EPUBPreferences(
            fontFamily: fontFamily,
            fontSize: fontSize,
            lineHeight: lineHeight,
            publisherStyles: false,
            scroll: scroll,
            textAlign: justify ? .justify : nil,
            theme: theme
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
