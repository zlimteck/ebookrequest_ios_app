import SwiftUI

/// Per-indexer category selection + search toggle (`PUT /api/connectors/prowlarr/indexers/:id/categories`),
/// shown behind a `NavigationLink` from `ConnectorsView`'s Prowlarr section rather than inline —
/// a Prowlarr instance can have a dozen indexers, each with its own long category tree.
struct ProwlarrIndexersView: View {
    @Bindable var viewModel: ConnectorsViewModel
    @State private var query = ""

    private var filteredIndexers: [ProwlarrIndexer] {
        guard !query.trimmingCharacters(in: .whitespaces).isEmpty else { return viewModel.prowlarrIndexers }
        return viewModel.prowlarrIndexers.filter { $0.name.localizedCaseInsensitiveContains(query) }
    }

    var body: some View {
        List {
            if let error = viewModel.prowlarrIndexersErrorMessage {
                Text(error).foregroundStyle(AppTheme.statusRed)
                    .listRowBackground(AppTheme.cardFill)
            }
            if viewModel.isLoadingProwlarrIndexers {
                ProgressView().tint(AppTheme.brand).frame(maxWidth: .infinity)
                    .listRowBackground(Color.clear)
            }
            ForEach(filteredIndexers) { indexer in
                NavigationLink {
                    ProwlarrIndexerCategoriesView(viewModel: viewModel, indexer: indexer)
                } label: {
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text(indexer.name).font(.body.weight(.medium))
                            if !indexer.enabled {
                                Text("Désactivé dans Prowlarr").font(.caption2).foregroundStyle(AppTheme.statusRed)
                            }
                        }
                        Text(indexer.searchEnabled
                            ? (indexer.selectedCategories.isEmpty ? "Recherché · toutes catégories" : "Recherché · \(indexer.selectedCategories.count) catégorie(s)")
                            : "Non recherché"
                        )
                        .font(.caption)
                        .foregroundStyle(AppTheme.textSecondary)
                    }
                }
                .listRowBackground(AppTheme.cardFill)
            }
        }
        .scrollContentBackground(.hidden)
        .background { DashboardBackground() }
        .navigationTitle("Indexeurs Prowlarr")
        .navigationBarTitleDisplayMode(.inline)
        .searchable(text: $query, prompt: "Filtrer les indexeurs")
        .task { await viewModel.loadProwlarrIndexers() }
        .refreshable { await viewModel.loadProwlarrIndexers() }
    }
}

private struct ProwlarrIndexerCategoriesView: View {
    @Bindable var viewModel: ConnectorsViewModel
    let indexer: ProwlarrIndexer
    @State private var query = ""

    private var current: ProwlarrIndexer {
        viewModel.prowlarrIndexers.first { $0.id == indexer.id } ?? indexer
    }

    private var filteredCategories: [ProwlarrIndexer.Category] {
        guard !query.trimmingCharacters(in: .whitespaces).isEmpty else { return current.availableCategories }
        return current.availableCategories.filter { $0.name.localizedCaseInsensitiveContains(query) }
    }

    var body: some View {
        List {
            Section {
                Toggle("Rechercher sur cet indexeur", isOn: Binding(
                    get: { current.searchEnabled },
                    set: { _ in Task { await viewModel.toggleProwlarrIndexerSearch(current) } }
                ))
                .tint(AppTheme.brand)
            }
            .listRowBackground(AppTheme.cardFill)

            Section {
                ForEach(filteredCategories) { category in
                    let isSelected = current.selectedCategories.contains(category.id)
                    Button {
                        Task { await viewModel.toggleProwlarrIndexerCategory(current, categoryId: category.id) }
                    } label: {
                        HStack {
                            Text(category.name).foregroundStyle(AppTheme.textPrimary)
                            Spacer()
                            if isSelected {
                                Image(systemName: "checkmark").foregroundStyle(AppTheme.brand)
                            }
                        }
                    }
                }
            } header: {
                Text("Catégories")
            } footer: {
                Text("Aucune catégorie cochée = toutes les catégories de cet indexeur sont recherchées.")
            }
            .listRowBackground(AppTheme.cardFill)
        }
        .scrollContentBackground(.hidden)
        .background { DashboardBackground() }
        .navigationTitle(indexer.name)
        .navigationBarTitleDisplayMode(.inline)
        .searchable(text: $query, prompt: "Filtrer les catégories")
    }
}
