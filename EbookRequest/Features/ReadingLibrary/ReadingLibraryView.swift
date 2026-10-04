import SwiftUI

struct ReadingLibraryView: View {
    @Environment(SessionManager.self) private var session
    @Binding var path: NavigationPath
    @State private var viewModel: ReadingLibraryViewModel?
    @State private var isPresentingAddBook = false
    /// Set right before presenting the sheet, from the empty-search-results "Ajouter ce livre"
    /// button — same pattern as `RequestListView.newRequestInitialQuery`. The plain toolbar "+"
    /// button resets it to empty.
    @State private var newEntryInitialQuery = ""
    /// Forces a fresh `AddToReadingListView` identity on every presentation — same reasoning as
    /// `RequestListView.newRequestSheetID`: without it, a sheet reopened after already being
    /// opened once can reuse the previous presentation's own `@State private var viewModel`
    /// (already non-nil), so a new `newEntryInitialQuery` never reaches it.
    @State private var newEntrySheetID = UUID()
    /// Set by `.onReceive(.openReadingEntry)` when the matching entry isn't loaded yet — applied
    /// as soon as `viewModel.entries` comes in, since a cold launch races the Spotlight handoff
    /// against this view's own `load()`.
    @State private var pendingSpotlightEntryId: String?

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
                    newEntryInitialQuery = ""
                    newEntrySheetID = UUID()
                    isPresentingAddBook = true
                } label: {
                    Label("Ajouter un livre", systemImage: "plus")
                }
            }
        }
        .sheet(isPresented: $isPresentingAddBook) {
            NavigationStack {
                AddToReadingListView(initialQuery: newEntryInitialQuery, onAdded: {
                    isPresentingAddBook = false
                    Task { await viewModel?.load() }
                })
            }
            .id(newEntrySheetID)
        }
        .task {
            if viewModel == nil {
                viewModel = ReadingLibraryViewModel(client: session.apiClient)
            }
            await viewModel?.load()
            pushPendingSpotlightEntryIfNeeded()
        }
        .onReceive(NotificationCenter.default.publisher(for: .openReadingEntry)) { notification in
            guard let entryId = notification.object as? String else { return }
            pendingSpotlightEntryId = entryId
            pushPendingSpotlightEntryIfNeeded()
        }
    }

    /// A Spotlight tap can arrive before `viewModel.entries` is loaded (cold launch) or after
    /// (app already running, tab already visited) — this covers both, retrying once `load()`
    /// finishes if the entry wasn't found yet.
    private func pushPendingSpotlightEntryIfNeeded() {
        guard let entryId = pendingSpotlightEntryId,
              let entry = viewModel?.entries.first(where: { $0.id == entryId }) else { return }
        pendingSpotlightEntryId = nil
        path.append(entry)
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
                    emptyState(viewModel)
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
                            .tint(AppTheme.statusRed)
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
            Picker("Trier par", selection: $viewModel.sortOption) {
                ForEach(LibrarySort.allCases) { sort in
                    Text(sort.displayName).tag(sort)
                }
            }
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
        case .reading: return "Aucun livre en cours"
        case .read: return "Aucun livre lu"
        }
    }

    /// Same reasoning as `RequestListView.emptyState`: the generic message used to show
    /// regardless of whether a search was active, which read as "your library is empty" even
    /// when it just had nothing matching the typed text — and, separately, a result that exists
    /// but is hidden by the status filter shouldn't be offered as something to (re-)add.
    @ViewBuilder
    private func emptyState(_ viewModel: ReadingLibraryViewModel) -> some View {
        let query = viewModel.searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        if query.isEmpty {
            ContentUnavailableView(
                emptyStateTitle(for: viewModel.statusFilter),
                systemImage: "books.vertical",
                description: Text("Les livres depuis vos demandes complétées sont ajoutés automatiquement, ou ajoutez-en un avec le bouton +.")
            )
        } else if viewModel.searchMatchesHiddenByStatusFilter {
            VStack(spacing: 16) {
                ContentUnavailableView(
                    "Masqué par le filtre",
                    systemImage: "line.3.horizontal.decrease.circle",
                    description: Text("Un livre correspond à « \(query) », mais pas au filtre sélectionné.")
                )
                Button {
                    viewModel.statusFilter = .all
                } label: {
                    Text("Afficher tous les livres")
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .tint(AppTheme.brand)
            }
            .padding(.horizontal)
        } else {
            VStack(spacing: 16) {
                WrappingContentUnavailableView(
                    title: "Aucun livre pour « \(query) »",
                    systemImage: "books.vertical",
                    description: "Aucun livre de votre bibliothèque ne correspond à cette recherche."
                )
                Button {
                    newEntryInitialQuery = query
                    newEntrySheetID = UUID()
                    isPresentingAddBook = true
                } label: {
                    Text("Ajouter « \(query) » à la bibliothèque")
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .tint(AppTheme.brand)
            }
            .padding(.horizontal)
        }
    }
}
