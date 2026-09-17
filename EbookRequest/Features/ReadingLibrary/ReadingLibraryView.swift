import SwiftUI

struct ReadingLibraryView: View {
    @Environment(SessionManager.self) private var session
    @State private var viewModel: ReadingLibraryViewModel?
    @State private var isPresentingAddBook = false

    var body: some View {
        ZStack {
            DashboardBackground()

            Group {
                if let viewModel {
                    content(viewModel)
                } else {
                    ProgressView().tint(AppTheme.brand)
                }
            }
        }
        .navigationTitle(AppSection.readingLibrary.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if let viewModel {
                ToolbarItem(placement: .primaryAction) {
                    statusFilterMenu(viewModel)
                }
            }
            ToolbarItem(placement: .primaryAction) {
                Button {
                    isPresentingAddBook = true
                } label: {
                    Label("Ajouter un livre", systemImage: "plus")
                }
            }
        }
        .sheet(isPresented: $isPresentingAddBook) {
            NavigationStack {
                AddToReadingListView(onAdded: {
                    isPresentingAddBook = false
                    Task { await viewModel?.load() }
                })
            }
        }
        .task {
            if viewModel == nil {
                viewModel = ReadingLibraryViewModel(client: session.apiClient)
            }
            await viewModel?.load()
        }
    }

    @ViewBuilder
    private func content(_ viewModel: ReadingLibraryViewModel) -> some View {
        @Bindable var viewModel = viewModel

        List {
            if viewModel.isShowingCachedData, let updatedAt = viewModel.cacheUpdatedAt {
                OfflineBanner(updatedAt: updatedAt)
                    .listRowSeparator(.hidden)
                    .listRowBackground(Color.clear)
            }

            if let errorMessage = viewModel.errorMessage {
                    Label(errorMessage, systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(AppTheme.statusRed)
                        .listRowSeparator(.hidden)
                        .listRowBackground(Color.clear)
                }

                if viewModel.filteredEntries.isEmpty && !viewModel.isLoading {
                    ContentUnavailableView(
                        emptyStateTitle(for: viewModel.statusFilter),
                        systemImage: "books.vertical",
                        description: Text("Les livres depuis vos demandes complétées sont ajoutés automatiquement, ou ajoutez-en un avec le bouton +.")
                    )
                    .listRowSeparator(.hidden)
                    .listRowBackground(Color.clear)
                } else {
                    ForEach(viewModel.filteredEntries) { entry in
                        NavigationLink(value: entry) {
                            ReadingEntryRow(entry: entry)
                        }
                        .dashboardCard(cornerRadius: 16, padding: 12)
                        .listRowSeparator(.hidden)
                        .listRowBackground(Color.clear)
                        .listRowInsets(EdgeInsets(top: 4, leading: 20, bottom: 4, trailing: 20))
                        .swipeActions(edge: .trailing) {
                            Button(role: .destructive) {
                                Task { await viewModel.delete(entry) }
                            } label: {
                                Label("Retirer", systemImage: "trash")
                            }
                        }
                        .swipeActions(edge: .leading) {
                            Button {
                                Task { await viewModel.toggleStatus(entry) }
                            } label: {
                                Label(
                                    entry.status == .unread ? "Marquer comme lu" : "Marquer comme non lu",
                                    systemImage: entry.status == .unread ? "checkmark.circle" : "arrow.uturn.backward.circle"
                                )
                            }
                            .tint(entry.status == .unread ? AppTheme.statusGreen : AppTheme.textSecondary)
                        }
                    }
                }
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .searchable(text: $viewModel.searchText, placement: .navigationBarDrawer(displayMode: .always), prompt: "Titre ou auteur")
            .refreshable { await viewModel.load() }
        .navigationDestination(for: ReadingEntry.self) { entry in
            ReadingEntryDetailView(entry: entry, client: session.apiClient)
        }
    }

    private func statusFilterMenu(_ viewModel: ReadingLibraryViewModel) -> some View {
        @Bindable var viewModel = viewModel
        return Menu {
            Picker("Statut", selection: $viewModel.statusFilter) {
                ForEach(LibraryFilter.allCases) { filter in
                    Text(filter.displayName).tag(filter)
                }
            }
        } label: {
            Label(
                "Filtrer",
                systemImage: viewModel.statusFilter == .all ? "line.3.horizontal.decrease.circle" : "line.3.horizontal.decrease.circle.fill"
            )
        }
    }

    private func emptyStateTitle(for filter: LibraryFilter) -> String {
        switch filter {
        case .all: return "Aucun livre"
        case .unread: return "Aucun livre à lire"
        case .read: return "Aucun livre lu"
        }
    }
}
