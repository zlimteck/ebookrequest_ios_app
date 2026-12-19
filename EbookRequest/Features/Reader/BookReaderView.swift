import SwiftUI
import UIKit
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

/// Owns a `UIBackgroundTaskIdentifier` so the expiration handler and the normal completion path
/// share one idempotent `end()` — `@MainActor`, which also makes it `Sendable` for the handler.
@MainActor
private final class BackgroundTaskHandle {
    var identifier = UIBackgroundTaskIdentifier.invalid

    func end() {
        guard identifier != .invalid else { return }
        UIApplication.shared.endBackgroundTask(identifier)
        identifier = .invalid
    }
}

/// Full-screen reader for a book file already downloaded locally (see `BookDownloadViewModel`) —
/// EPUB, CBZ/CBR (comics) or PDF. MVP: renders the publication with Readium's own default look —
/// no table of contents or bookmarks yet, but resume-position works (see `BookReaderViewModel`).
/// Presented via `.fullScreenCover` from `BookDownloadButton`.
struct BookReaderView: View {
    let title: String
    /// Kept alongside `viewModel` (which also holds its own private copy, passed to its init
    /// below) rather than reaching into the view model for it — only needed here for the
    /// Handoff activity's `userInfo`, not worth exposing a public accessor on the view model
    /// just for that.
    private let bookId: String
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
    @State private var isPresentingSearch = false
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase

    init(
        fileURL: URL, title: String, bookId: String, remoteLocatorJSON: String? = nil,
        onProgressUpdate: ((Int) -> Void)? = nil, onLocationUpdate: ((String) -> Void)? = nil
    ) {
        self.title = title
        self.bookId = bookId
        self.onProgressUpdate = onProgressUpdate
        self.onLocationUpdate = onLocationUpdate
        _viewModel = State(initialValue: BookReaderViewModel(fileURL: fileURL, bookId: bookId, remoteLocatorJSON: remoteLocatorJSON))
    }

    /// Reports the last-known progress and position through the callers' commit closures. Safe to
    /// call more than once (background, then close): the `PUT`s just repeat the same values.
    private func flushProgress() {
        if let percent = viewModel.currentProgressPercent {
            onProgressUpdate?(percent)
        }
        if let locatorJSON = viewModel.currentLocatorJSON {
            onLocationUpdate?(locatorJSON)
        }
    }

    /// The commit closures start their own fire-and-forget `Task`s that this view can't await,
    /// and a backgrounded app is suspended within moments — so hold a background-task assertion
    /// for a short grace period (a `PUT` is a fraction of a second) before letting it go.
    private func flushProgressInBackground() {
        // A reference-type handle, not a captured `var`: the expiration handler is a `@Sendable`
        // closure, and mutating a local after it captured it ("mutated after capture by sendable
        // closure") is exactly what that rule rejects. The handle is also what makes ending the
        // task safe to call twice (iOS expiring it early, then our own timer below).
        let task = BackgroundTaskHandle()
        task.identifier = UIApplication.shared.beginBackgroundTask(withName: "reader-progress-sync") {
            task.end()
        }
        flushProgress()
        guard task.identifier != .invalid else { return }
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(8))
            task.end()
        }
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
                    if let pageLabel = viewModel.currentPageLabel {
                        ToolbarItem(placement: .principal) {
                            VStack(spacing: 0) {
                                Text(title).font(.headline).lineLimit(1)
                                Text(pageLabel).font(.caption2).foregroundStyle(AppTheme.textSecondary)
                                if let pagesLeft = viewModel.pagesLeftInChapter {
                                    Text(pagesLeft == 0 ? "Fin du chapitre" : "\(pagesLeft) page\(pagesLeft > 1 ? "s" : "") avant la fin du chapitre")
                                        .font(.caption2)
                                        .foregroundStyle(AppTheme.textTertiary)
                                }
                            }
                        }
                    }
                    // A separate icon button per action (table of contents, search, bookmark,
                    // settings, fullscreen) crowded out the principal item — on a narrow phone in
                    // portrait it pushed the page/chapter label out of the bar entirely. One menu
                    // button leaves that label all the room it needs.
                    ToolbarItem(placement: .primaryAction) {
                        Menu {
                            if !viewModel.tableOfContents.isEmpty || !viewModel.bookmarks.isEmpty {
                                Button {
                                    isPresentingTableOfContents = true
                                } label: {
                                    Label("Table des matières", systemImage: "list.bullet")
                                }
                            }
                            if viewModel.isSearchable {
                                Button {
                                    isPresentingSearch = true
                                } label: {
                                    Label("Rechercher", systemImage: "magnifyingglass")
                                }
                            }
                            if viewModel.currentLocator != nil {
                                Button {
                                    viewModel.toggleBookmark()
                                } label: {
                                    Label(
                                        viewModel.isCurrentLocationBookmarked ? "Retirer le signet" : "Ajouter un signet",
                                        systemImage: viewModel.isCurrentLocationBookmarked ? "bookmark.fill" : "bookmark"
                                    )
                                }
                            }
                            if kind.supportsReadingPreferences {
                                Button {
                                    isPresentingReadingSettings = true
                                } label: {
                                    Label("Réglages de lecture", systemImage: "textformat.size")
                                }
                            }
                            Button {
                                viewModel.isImmersive = true
                            } label: {
                                Label("Plein écran", systemImage: "arrow.up.left.and.arrow.down.right")
                            }
                        } label: {
                            Label("Options", systemImage: "ellipsis.circle")
                                .labelStyle(.iconOnly)
                                .font(.system(size: 17, weight: .semibold))
                        }
                    }
                }
            }
            .task {
                await viewModel.load()
            }
            // Handoff: continuing this on another device re-opens this request's detail screen
            // (`.openRequest`), not the reader itself directly — the target device needs the book
            // file downloaded locally first, same precondition as opening it from anywhere else.
            .userActivity(HandoffActivityType.reading) { activity in
                activity.title = "Reprendre « \(title) »"
                activity.userInfo = ["bookId": bookId]
                activity.isEligibleForHandoff = true
            }
            .onDisappear { flushProgress() }
            // Closing the reader isn't the only way a reading session ends: iOS can suspend and then
            // kill a backgrounded app without this view ever disappearing, which used to lose the
            // whole session's progress and position (and with them the cross-device resume).
            .onChange(of: scenePhase) { _, phase in
                guard phase == .background else { return }
                flushProgressInBackground()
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
            .sheet(isPresented: $isPresentingSearch) {
                BookSearchSheet(viewModel: viewModel) {
                    isPresentingSearch = false
                }
            }
        }
    }
}
