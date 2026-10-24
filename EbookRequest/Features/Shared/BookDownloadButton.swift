import SwiftUI

/// Downloads a completed request's file (`GET /api/requests/download/:id`) and lets the user
/// hand it to Apple Livres — via the share sheet's "Copier dans Livres" target — rather than
/// building a custom EPUB reader.
struct BookDownloadButton: View {
    let requestId: String
    let suggestedTitle: String
    var format: RequestFormat = .unspecified
    var thumbnail: String = ""
    /// Set by `RequestDetailView` when this screen was reached by continuing a reading-`Handoff`
    /// activity — jumps straight into the reader once `viewModel` resolves to `.readyToOpen`
    /// (the file is already downloaded locally), without the user having to tap "Lire" again.
    /// Does nothing if the file isn't downloaded here yet — Handoff only gets you this far in
    /// that case, same as tapping through from anywhere else.
    var autoOpenReader: Bool = false
    /// Only meaningful for a `ReadingEntry` — lets the caller commit the in-app reader's
    /// resume-position progress back onto `ReadingEntry.readingProgress`. `nil` (the default)
    /// when this button isn't backing a reading-library entry, e.g. from `RequestDetailView`.
    var onReaderProgressUpdate: ((Int) -> Void)?
    /// The linked `ReadingEntry.epubLocation` as last committed by any device, so the reader can
    /// resume at the right spot instead of the beginning — empty/`nil` when unknown (e.g. the
    /// caller hasn't fetched the entry, or there's no saved position yet).
    var initialEpubLocation: String?
    /// Reports the reader's resume-position locator (JSON) on close, mirroring
    /// `onReaderProgressUpdate` — lets the caller push it back onto `ReadingEntry.epubLocation`.
    var onReaderLocationUpdate: ((String) -> Void)?

    @Environment(SessionManager.self) private var session
    @State private var viewModel: BookDownloadViewModel?
    @State private var isPresentingReader = false

    private var fallbackFilename: String {
        let sanitizedTitle = suggestedTitle
            .components(separatedBy: CharacterSet(charactersIn: "/\\:"))
            .joined(separator: "-")
        let ext = format == .unspecified ? "epub" : format.rawValue
        return "\(sanitizedTitle).\(ext)"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            switch viewModel?.state ?? .idle {
            case .idle:
                Button {
                    Task { await viewModel?.start() }
                } label: {
                    Text("Lire").frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)

            case .downloading(let progress):
                // A real `Button` with `.buttonStyle(.bordered)`, not a hand-styled capsule —
                // the previous attempt (custom padding/height/capsule background) still didn't
                // match "Envoyer par email"'s actual system-drawn size and corner radius. Using
                // the exact same button construction (`Text(...).frame(maxWidth: .infinity)` +
                // `.buttonStyle(.bordered)`) guarantees an identical shape, not an approximation
                // — the whole pill doubles as the cancel action, no separate icon needed.
                Button {
                    viewModel?.cancel()
                } label: {
                    HStack(spacing: 8) {
                        if let progress {
                            ProgressView(value: progress).tint(AppTheme.brand)
                        } else {
                            ProgressView().tint(AppTheme.brand)
                        }
                        Label("Annuler", systemImage: "xmark")
                            .labelStyle(.iconOnly)
                    }
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)

            case .readyToOpen(let url):
                // Checked on the file itself, not the declared `format` — that field is often
                // `.unspecified` for library entries (see `knownIncompatibleFormat` below), while
                // the actual downloaded file's extension is always known. `.cbr` deliberately
                // left out — Readium has no RAR decompressor, so it would always fail; `.cbz`
                // (a ZIP archive) opens fine through the same navigator as EPUB.
                if ["epub", "cbz", "pdf"].contains(url.pathExtension.lowercased()) {
                    // One button, not two side by side — "Lire dans l'app" and "Ouvrir" used to
                    // sit next to each other permanently, which looked cluttered and pushed
                    // "Envoyer par email" onto its own row. Tapping the button reads in-app
                    // directly (the common case); the share-sheet alternative (someone's own
                    // reader app — Livres, KyBook…) is one tap further, inside the menu, not gone.
                    Menu {
                        Button {
                            isPresentingReader = true
                        } label: {
                            Label("Lire dans l'app", systemImage: "book")
                        }
                        ShareLink(item: url) {
                            Label("Ouvrir avec une autre application", systemImage: "square.and.arrow.up")
                        }
                    } label: {
                        Text("Lire").frame(maxWidth: .infinity)
                    } primaryAction: {
                        isPresentingReader = true
                    }
                    .buttonStyle(.borderedProminent)
                } else {
                    // No in-app reader for this format — a single action, so no menu needed.
                    // A `ShareLink` always opens the system "choose an app" sheet — it can't jump
                    // straight to Livres (not always installed, and no API to target it directly),
                    // so the label shouldn't promise that specific destination.
                    ShareLink(item: url) {
                        Text("Ouvrir").frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                }

            case .failed(let message):
                VStack(alignment: .leading, spacing: 6) {
                    Label(message, systemImage: "exclamationmark.triangle.fill")
                        .font(.footnote)
                        .foregroundStyle(.red)
                    Button("Réessayer") {
                        Task {
                            viewModel?.reset()
                            await viewModel?.start()
                        }
                    }
                    .font(.footnote)
                }
            }
        }
        .task {
            // Created here rather than lazily on first tap — the initializer checks whether
            // this request's file is already sitting in the Caches directory from a previous
            // download, so returning to this screen shows "Ouvrir" immediately instead of
            // "Lire" (which would otherwise silently re-download a file that's already there).
            if viewModel == nil {
                viewModel = BookDownloadViewModel(requestId: requestId, fallbackFilename: fallbackFilename, title: suggestedTitle, thumbnail: thumbnail, client: session.apiClient)
            }
            if autoOpenReader, case .readyToOpen = viewModel?.state {
                isPresentingReader = true
            }
        }
        .fullScreenCover(isPresented: $isPresentingReader) {
            if case .readyToOpen(let url) = viewModel?.state {
                BookReaderView(
                    fileURL: url, title: suggestedTitle, bookId: requestId, remoteLocatorJSON: initialEpubLocation,
                    onProgressUpdate: onReaderProgressUpdate, onLocationUpdate: onReaderLocationUpdate
                )
            }
        }
    }
}
