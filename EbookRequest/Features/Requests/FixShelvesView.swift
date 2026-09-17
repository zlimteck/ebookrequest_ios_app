import SwiftUI

/// "Corriger les étagères" — reachable from a completed request's detail screen. Same visual
/// pattern (`Form`, `DashboardBackground`, `AppTheme.cardFill` row background) as the
/// request-creation "Options avancées" sheet in `NewRequestView`, but backed by a live
/// Calibre-Web check for this specific already-completed request rather than the request's
/// original `selectedShelves`.
struct FixShelvesView: View {
    @State private var viewModel: FixShelvesViewModel
    @Environment(\.dismiss) private var dismiss

    init(requestId: String, isAdmin: Bool, client: APIClient) {
        _viewModel = State(initialValue: FixShelvesViewModel(requestId: requestId, isAdmin: isAdmin, client: client))
    }

    var body: some View {
        ZStack {
            DashboardBackground()

            if viewModel.isLoading {
                ProgressView().tint(AppTheme.brand)
            } else if !viewModel.calibreEnabled {
                ContentUnavailableView(
                    "Calibre-Web non configuré",
                    systemImage: "books.vertical",
                    description: Text("Active Calibre-Web dans Réglages pour corriger les étagères d'une demande.")
                )
            } else {
                Form {
                    Section {
                        ForEach(viewModel.ownShelves) { shelf in
                            Toggle(isOn: Binding(
                                get: { viewModel.selectedShelves.contains(shelf.name) },
                                set: { _ in viewModel.toggleOwnShelf(shelf.name) }
                            )) {
                                HStack {
                                    Text(shelf.name)
                                    if shelf.isDefault {
                                        Text("par défaut").font(.caption2).foregroundStyle(AppTheme.textTertiary)
                                    }
                                }
                            }
                        }
                    } header: {
                        Text("Étagères Calibre-Web")
                    } footer: {
                        Text("Vérifié en direct sur Calibre-Web à l'ouverture — reflète l'état réel, pas forcément ce qui avait été sélectionné à la création de la demande.")
                    }
                    .listRowBackground(AppTheme.cardFill)

                    if viewModel.isAdmin && !viewModel.shelfTargetUsers.isEmpty {
                        Section("Pousser aussi vers d'autres utilisateurs") {
                            ForEach(viewModel.shelfTargetUsers) { target in
                                DisclosureGroup(target.username) {
                                    ForEach(target.shelves) { shelf in
                                        Toggle(shelf.name, isOn: Binding(
                                            get: { viewModel.extraShelfSelections[target.id]?.contains(shelf.name) == true },
                                            set: { _ in viewModel.toggleExtraShelf(userId: target.id, shelf: shelf.name) }
                                        ))
                                    }
                                }
                            }
                        }
                        .listRowBackground(AppTheme.cardFill)
                    }

                    if let resultMessage = viewModel.resultMessage {
                        Section {
                            Text(resultMessage).foregroundStyle(AppTheme.statusGreen)
                        }
                        .listRowBackground(AppTheme.cardFill)
                    }

                    if let errorMessage = viewModel.errorMessage {
                        Section {
                            Text(errorMessage).foregroundStyle(AppTheme.statusRed)
                        }
                        .listRowBackground(AppTheme.cardFill)
                    }
                }
                .scrollContentBackground(.hidden)
            }
        }
        .navigationTitle("Corriger les étagères")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Fermer") { dismiss() }
            }
            ToolbarItem(placement: .confirmationAction) {
                if viewModel.isSaving {
                    ProgressView().tint(AppTheme.brand)
                } else {
                    Button("Envoyer") { Task { await viewModel.save() } }
                        .disabled(!viewModel.calibreEnabled)
                }
            }
        }
        .task { await viewModel.load() }
    }
}
