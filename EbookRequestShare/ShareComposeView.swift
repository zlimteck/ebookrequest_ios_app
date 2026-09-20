import SwiftUI

/// Minimal, unbranded form (no `AppTheme`/`DashboardBackground` — those live in the main app
/// target only) since share-sheet extensions are expected to look like a native system sheet,
/// not a mini version of the app.
struct ShareComposeView: View {
    let initialLink: String
    let initialTitle: String
    let onDone: () -> Void
    let onCancel: () -> Void

    @State private var viewModel = ShareViewModel()

    var body: some View {
        NavigationStack {
            Form {
                if !viewModel.isAuthenticated {
                    Section {
                        Label("Ouvre EbookRequest et connecte-toi avant d'utiliser le partage.", systemImage: "exclamationmark.triangle")
                    }
                } else if viewModel.isSubmitted {
                    Section {
                        Label("Demande envoyée.", systemImage: "checkmark.circle.fill")
                            .foregroundStyle(.green)
                    }
                } else {
                    Section("Livre") {
                        TextField("Titre", text: $viewModel.title)
                            .onSubmit { Task { await viewModel.searchFromTitleField() } }
                        HStack {
                            TextField("Auteur", text: $viewModel.author)
                            if viewModel.isMatching {
                                ProgressView()
                            }
                        }
                        if viewModel.candidates.count > 1 {
                            Menu {
                                ForEach(viewModel.candidates) { candidate in
                                    Button {
                                        viewModel.apply(candidate)
                                    } label: {
                                        Text(candidateLabel(candidate))
                                    }
                                }
                            } label: {
                                Label("Autres correspondances", systemImage: "books.vertical")
                            }
                        }
                    }
                    Section("Lien") {
                        Text(viewModel.link.isEmpty ? "Aucun lien détecté" : viewModel.link)
                            .foregroundStyle(.secondary)
                            .lineLimit(2)
                    }
                    if let error = viewModel.errorMessage {
                        Section {
                            Text(error).foregroundStyle(.red)
                        }
                    }

                    Section {
                        Text("Fonctionnalité en version alpha : le titre, l'auteur et le lien détectés automatiquement peuvent être imprécis ou manquants selon l'app depuis laquelle tu partages. Vérifie et corrige si besoin avant d'envoyer.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .navigationTitle("Nouvelle demande")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Annuler", action: onCancel)
                }
                ToolbarItem(placement: .confirmationAction) {
                    if viewModel.isSubmitted {
                        Button("Fermer", action: onDone)
                    } else {
                        Button("Envoyer") {
                            Task {
                                await viewModel.submit()
                                if viewModel.isSubmitted {
                                    try? await Task.sleep(for: .seconds(1))
                                    onDone()
                                }
                            }
                        }
                        .disabled(!viewModel.canSubmit)
                    }
                }
            }
        }
        .task {
            viewModel.link = initialLink
            viewModel.title = initialTitle
            await viewModel.prepare()
            await viewModel.matchSharedContent(rawText: initialTitle, link: initialLink)
        }
    }

    private func candidateLabel(_ candidate: GoogleBookResult) -> String {
        candidate.authorsText.isEmpty ? candidate.volumeInfo.title : "\(candidate.volumeInfo.title) (\(candidate.authorsText))"
    }
}
