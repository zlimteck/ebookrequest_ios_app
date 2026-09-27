import SwiftUI

struct AdminRequestsListView: View {
    @Environment(SessionManager.self) private var session
    @State private var viewModel: AdminRequestsViewModel?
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
