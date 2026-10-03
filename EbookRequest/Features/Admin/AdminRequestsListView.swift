import SwiftUI

struct AdminRequestsListView: View {
    @Environment(SessionManager.self) private var session
    @State private var viewModel: AdminRequestsViewModel?
    /// Swiping sets this instead of deleting immediately — a confirmation step, same as the
    /// toolbar button this swipe action replaced used to show, since this bypasses the
    /// pending/canceled-only restriction a regular user is held to and notifies them either way.
    @State private var pendingDelete: BookRequest?
    var pendingRequestId: Binding<String?> = .constant(nil)
    var path: Binding<NavigationPath> = .constant(NavigationPath())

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
        .navigationTitle("Toutes les demandes")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if let viewModel {
                ToolbarItem(placement: .primaryAction) {
                    statusFilterMenu(viewModel)
                }
            }
        }
        .task {
            if viewModel == nil {
                viewModel = AdminRequestsViewModel(client: session.apiClient)
            }
            await viewModel?.load()
            pushPendingRequestIfNeeded()
        }
        .confirmationDialog("Supprimer cette demande ?", isPresented: Binding(
            get: { pendingDelete != nil },
            set: { if !$0 { pendingDelete = nil } }
        ), titleVisibility: .visible) {
            Button("Supprimer", role: .destructive) {
                if let request = pendingDelete {
                    Task { await viewModel?.delete(request) }
                }
                pendingDelete = nil
            }
        } message: {
            Text("Cette action est définitive, quel que soit le statut de la demande.")
        }
    }

    private func pushPendingRequestIfNeeded() {
        guard let requestId = pendingRequestId.wrappedValue,
              let request = viewModel?.requests.first(where: { $0.id == requestId }) else { return }
        pendingRequestId.wrappedValue = nil
        path.wrappedValue.append(request)
    }

    @ViewBuilder
    private func content(_ viewModel: AdminRequestsViewModel) -> some View {
        @Bindable var viewModel = viewModel

        List {
            if let errorMessage = viewModel.errorMessage {
                Label(errorMessage, systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(AppTheme.statusRed)
                    .listRowSeparator(.hidden)
                    .listRowBackground(Color.clear)
            }

            ForEach(viewModel.filteredRequests) { request in
                NavigationLink(value: request) {
                    DashboardRequestRow(request: request, username: request.username)
                }
                .dashboardCard(cornerRadius: 16, padding: 12)
                .listRowSeparator(.hidden)
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets(top: 4, leading: 20, bottom: 4, trailing: 20))
                // Swipe, not a toolbar button on the detail screen — deleting straight from the
                // list is one gesture instead of "open the request, then tap trash", and matches
                // every other destructive list action in this app (Bibliothèque, Demandes...).
                .swipeActions(edge: .trailing) {
                    Button(role: .destructive) {
                        pendingDelete = request
                    } label: {
                        Label("Supprimer", systemImage: "trash")
                    }
                    .tint(AppTheme.statusRed)
                }
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .searchable(text: $viewModel.searchText, placement: .navigationBarDrawer(displayMode: .always), prompt: "Titre, auteur ou utilisateur")
        .refreshable { await viewModel.load() }
        .navigationDestination(for: BookRequest.self) { request in
            AdminRequestDetailView(request: request, client: session.apiClient)
        }
    }

    private func statusFilterMenu(_ viewModel: AdminRequestsViewModel) -> some View {
        @Bindable var viewModel = viewModel
        return Menu {
            Picker("Statut", selection: $viewModel.statusFilter) {
                Text("Toutes").tag(RequestStatus?.none)
                ForEach(RequestStatus.allCases) { status in
                    Text(status.displayName).tag(RequestStatus?.some(status))
                }
            }
        } label: {
            Label(
                "Filtrer",
                systemImage: viewModel.statusFilter == nil ? "line.3.horizontal.decrease.circle" : "line.3.horizontal.decrease.circle.fill"
            )
        }
        .onChange(of: viewModel.statusFilter) { _, _ in
            Task { await viewModel.load() }
        }
    }
}
