import SwiftUI

/// Downloads a completed request's file (`GET /api/requests/download/:id`) and lets the user
/// hand it to Apple Livres — via the share sheet's "Copier dans Livres" target — rather than
/// building a custom EPUB reader.
struct BookDownloadButton: View {
    let requestId: String
    let suggestedTitle: String
    var format: RequestFormat = .unspecified
    var thumbnail: String = ""

    @Environment(SessionManager.self) private var session
    @State private var viewModel: BookDownloadViewModel?

    private var fallbackFilename: String {
        let sanitizedTitle = suggestedTitle
            .components(separatedBy: CharacterSet(charactersIn: "/\\:"))
            .joined(separator: "-")
        let ext = format == .unspecified ? "epub" : format.rawValue
        return "\(sanitizedTitle).\(ext)"
    }

    /// Only warn when we positively know Livres won't recognize the format — `.unspecified`
    /// (the common case for library entries, where the request's format isn't available) stays silent.
    private var knownIncompatibleFormat: Bool {
        [.mobi, .azw3, .fb2, .cbz, .cbr].contains(format)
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
                VStack(alignment: .leading, spacing: 8) {
                    if let progress {
                        ProgressView(value: progress) { Text("Téléchargement…") }
                    } else {
                        ProgressView("Téléchargement…")
                    }
                    Button("Annuler", role: .cancel) { viewModel?.cancel() }
                        .font(.footnote)
                }

            case .readyToOpen(let url):
                // A `ShareLink` always opens the system "choose an app" sheet — it can't jump
                // straight to Livres (not always installed, and no API to target it directly),
                // so the label shouldn't promise that specific destination.
                ShareLink(item: url) {
                    Text("Ouvrir").frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)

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

            if knownIncompatibleFormat {
                Text("Le format \(format.displayName) n'est pas pris en charge nativement par Livres, une autre application pourra l'ouvrir depuis le menu de partage.")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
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
        }
    }
}
