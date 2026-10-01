import SwiftUI
import ReadiumNavigator

/// SwiftUI wrapper for a Readium navigator's `UIViewController` (EPUB, CBZ/CBR or PDF — all three
/// are plain `UIViewController`s) — no SwiftUI-native equivalent, hosted via
/// `UIViewControllerRepresentable` as documented by Readium itself. Avoid adding SwiftUI touch
/// modifiers on top of this — they'd intercept the gestures the navigator needs for page
/// turns/scrolling.
private struct BookNavigatorRepresentable: UIViewControllerRepresentable {
    let viewController: UIViewController

    func makeUIViewController(context: Context) -> UIViewController { viewController }
    func updateUIViewController(_ uiViewController: UIViewController, context: Context) {}
}

/// Full-screen reader for a book file already downloaded locally (see `BookDownloadViewModel`) —
/// EPUB, CBZ/CBR (comics) or PDF. MVP: renders the publication with Readium's own default look —
/// no table of contents or bookmarks yet, but resume-position works (see `BookReaderViewModel`).
/// Presented via `.fullScreenCover` from `BookDownloadButton`.
struct BookReaderView: View {
    let title: String
    /// Reports the last-known reading progress (0-100) once, when the reader closes — not on
    /// every location change, to match the rest of the app's "commit on close" pattern for this
    /// kind of low-stakes state (e.g. `ReadingLibraryDetailViewModel.commitProgress()`, only
    /// called at the end of a slider drag, not continuously either).
    var onProgressUpdate: ((Int) -> Void)?
    /// Reports the last-known Readium `Locator` (as JSON) once, at the same close point as
    /// `onProgressUpdate` — lets the caller push it to `ReadingEntry.epubLocation` for
    /// cross-device resume (see `BookReaderViewModel.currentLocatorJSON`).
    var onLocationUpdate: ((String) -> Void)?
    @State private var viewModel: BookReaderViewModel
    @State private var isPresentingTableOfContents = false
    @State private var isPresentingReadingSettings = false
    @Environment(\.dismiss) private var dismiss

    init(
        fileURL: URL, title: String, bookId: String, remoteLocatorJSON: String? = nil,
        onProgressUpdate: ((Int) -> Void)? = nil, onLocationUpdate: ((String) -> Void)? = nil
    ) {
        self.title = title
        self.onProgressUpdate = onProgressUpdate
        self.onLocationUpdate = onLocationUpdate
        _viewModel = State(initialValue: BookReaderViewModel(fileURL: fileURL, bookId: bookId, remoteLocatorJSON: remoteLocatorJSON))
    }

    var body: some View {
        NavigationStack {
            Group {
                switch viewModel.state {
                case .loading:
                    ProgressView().tint(AppTheme.brand)
                case .ready(_, let kind):
                    // No `.ignoresSafeArea()` here — the navigator's raw UIKit content has no
                    // concept of the SwiftUI nav bar sitting above it, so ignoring the safe area
                    // let both the chapter list and the reading text render up underneath the
                    // nav bar (and the Dynamic Island above that), instead of starting below it.
                    BookNavigatorRepresentable(viewController: kind.viewController)
                case .failed(let message):
                    ContentUnavailableView(
                        "Lecture impossible",
                        systemImage: "exclamationmark.triangle",
                        description: Text(message)
                    )
                }
            }
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            // Hides the nav bar, status bar and home indicator together for an immersive read —
            // exiting is by tapping the page again (registered as a Readium tap observer in the
            // view model), not a button, since the toolbar that would hold it is what's hidden.
            .toolbar(viewModel.isImmersive ? .hidden : .visible, for: .navigationBar)
            .statusBarHidden(viewModel.isImmersive)
            .persistentSystemOverlays(viewModel.isImmersive ? .hidden : .automatic)
            .animation(.default, value: viewModel.isImmersive)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button {
                        dismiss()
                    } label: {
                        Label("Fermer", systemImage: "xmark")
                            .labelStyle(.iconOnly)
                            .font(.system(size: 17, weight: .semibold))
                    }
                }
                if case .ready(_, let kind) = viewModel.state {
                    if !viewModel.tableOfContents.isEmpty {
                        ToolbarItem(placement: .primaryAction) {
                            Button {
                                isPresentingTableOfContents = true
                            } label: {
                                Label("Table des matières", systemImage: "list.bullet")
                                    .labelStyle(.iconOnly)
                                    .font(.system(size: 17, weight: .semibold))
                            }
                        }
                    }
                    if kind.supportsReadingPreferences {
                        ToolbarItem(placement: .primaryAction) {
                            Button {
                                isPresentingReadingSettings = true
                            } label: {
                                Label("Réglages de lecture", systemImage: "textformat.size")
                                    .labelStyle(.iconOnly)
                                    .font(.system(size: 17, weight: .semibold))
                            }
                        }
                    }
                    ToolbarItem(placement: .primaryAction) {
                        Button {
                            viewModel.isImmersive = true
                        } label: {
                            Label("Plein écran", systemImage: "arrow.up.left.and.arrow.down.right")
                                .labelStyle(.iconOnly)
                                .font(.system(size: 17, weight: .semibold))
                        }
                    }
                }
            }
            .task {
                await viewModel.load()
            }
            .onDisappear {
                if let percent = viewModel.currentProgressPercent {
                    onProgressUpdate?(percent)
                }
                if let locatorJSON = viewModel.currentLocatorJSON {
                    onLocationUpdate?(locatorJSON)
                }
            }
            .sheet(isPresented: $isPresentingTableOfContents) {
                ReaderTableOfContentsSheet(viewModel: viewModel) {
                    isPresentingTableOfContents = false
                }
            }
            .sheet(isPresented: $isPresentingReadingSettings) {
                ReaderSettingsSheet(viewModel: viewModel)
                    .presentationDetents([.medium])
            }
        }
    }
}
