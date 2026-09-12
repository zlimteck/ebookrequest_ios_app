import SwiftUI

struct GlobalSearchView: View {
    @Environment(SessionManager.self) private var session
    @Environment(\.dismiss) private var dismiss
    @State private var viewModel: GlobalSearchViewModel?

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
        .navigationTitle("Recherche")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Fermer") { dismiss() }
            }
        }
        .task {
            if viewModel == nil {
                viewModel = GlobalSearchViewModel(client: session.apiClient, isAdmin: session.currentUser?.isAdmin == true)
            }
        }
    }

    @ViewBuilder
    private func content(_ viewModel: GlobalSearchViewModel) -> some View {
        @Bindable var viewModel = viewModel

        List {
            if let errorMessage = viewModel.errorMessage {
                Label(errorMessage, systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(AppTheme.statusRed)
                    .listRowSeparator(.hidden)
                    .listRowBackground(Color.clear)
            }

            if let demandes = viewModel.results.demandes, !demandes.isEmpty {
                Section("Mes demandes") {
                    ForEach(demandes) { summary in
                        requestRow(summary, isAdmin: false) {
                            Task { await viewModel.openRequest(summary) }
                        }
                    }
                }
            }

            if let bibliotheque = viewModel.results.bibliotheque, !bibliotheque.isEmpty {
                Section("Bibliothèque") {
                    ForEach(bibliotheque) { summary in
                        readingRow(summary) {
                            Task { await viewModel.openReading(summary) }
                        }
                    }
                }
            }

            if let toutesLesDemandes = viewModel.results.toutesLesDemandes, !toutesLesDemandes.isEmpty {
                Section("Toutes les demandes") {
                    ForEach(toutesLesDemandes) { summary in
                        requestRow(summary, isAdmin: true) {
                            Task { await viewModel.openAdminRequest(summary) }
                        }
                    }
                }
            }

            if let utilisateurs = viewModel.results.utilisateurs, !utilisateurs.isEmpty {
                Section("Utilisateurs") {
                    ForEach(utilisateurs) { summary in
                        userRow(summary) {
                            Task { await viewModel.openUser(summary) }
                        }
                    }
                }
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .overlay {
            if viewModel.query.trimmingCharacters(in: .whitespaces).count >= 2
                && viewModel.results.isEmpty && !viewModel.isSearching {
                ContentUnavailableView.search(text: viewModel.query)
            } else if viewModel.query.isEmpty {
                ContentUnavailableView(
                    "Rechercher",
                    systemImage: "magnifyingglass",
                    description: Text("Vos demandes et votre bibliothèque\(viewModel.isAdmin ? ", ainsi que toutes les demandes et les utilisateurs" : "").")
                )
            }
        }
        .overlay {
            if viewModel.isResolving {
                ZStack {
                    Color.black.opacity(0.2).ignoresSafeArea()
                    ProgressView().tint(AppTheme.brand)
                }
            }
        }
        .searchable(text: $viewModel.query, placement: .navigationBarDrawer(displayMode: .always), prompt: "Titre, auteur, utilisateur…")
        .onSubmit(of: .search) { Task { await viewModel.search() } }
        .onChange(of: viewModel.query) { _, newQuery in
            Task {
                try? await Task.sleep(for: .milliseconds(400))
                if viewModel.query == newQuery { await viewModel.search() }
            }
        }
        .navigationDestination(item: $viewModel.destination) { destination in
            switch destination {
            case .request(let request):
                RequestDetailView(request: request, client: session.apiClient)
            case .adminRequest(let request):
                AdminRequestDetailView(request: request, client: session.apiClient)
            case .reading(let entry):
                ReadingEntryDetailView(entry: entry, client: session.apiClient)
            case .user(let user):
                AdminUserEditView(user: user, client: session.apiClient, onSave: { _ in })
            }
        }
    }

    private func requestRow(_ summary: SearchRequestSummary, isAdmin: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(summary.title).font(.subheadline.weight(.medium)).foregroundStyle(AppTheme.textPrimary).lineLimit(1)
                    Text(isAdmin ? (summary.username ?? summary.author) : summary.author)
                        .font(.caption)
                        .foregroundStyle(AppTheme.textSecondary)
                        .lineLimit(1)
                }
                Spacer()
                statusPill(summary.status)
            }
        }
        .buttonStyle(.plain)
        .dashboardCard(cornerRadius: 14, padding: 10)
        .listRowSeparator(.hidden)
        .listRowBackground(Color.clear)
        .listRowInsets(EdgeInsets(top: 4, leading: 20, bottom: 4, trailing: 20))
    }

    private func readingRow(_ summary: SearchReadingSummary, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(summary.title).font(.subheadline.weight(.medium)).foregroundStyle(AppTheme.textPrimary).lineLimit(1)
                    Text(summary.author).font(.caption).foregroundStyle(AppTheme.textSecondary).lineLimit(1)
                }
                Spacer()
                if let progress = summary.readingProgress, summary.status == .unread, progress > 0 {
                    Text("\(progress)%").font(.caption2.weight(.semibold)).foregroundStyle(AppTheme.brand)
                } else {
                    Text(summary.status.displayName).font(.caption2).foregroundStyle(AppTheme.textTertiary)
                }
            }
        }
        .buttonStyle(.plain)
        .dashboardCard(cornerRadius: 14, padding: 10)
        .listRowSeparator(.hidden)
        .listRowBackground(Color.clear)
        .listRowInsets(EdgeInsets(top: 4, leading: 20, bottom: 4, trailing: 20))
    }

    private func userRow(_ summary: SearchUserSummary, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(summary.username).font(.subheadline.weight(.medium)).foregroundStyle(AppTheme.textPrimary).lineLimit(1)
                    if let email = summary.email {
                        Text(email).font(.caption).foregroundStyle(AppTheme.textSecondary).lineLimit(1)
                    }
                }
                Spacer()
                if summary.role == .admin {
                    Text("Admin").font(.caption2.weight(.semibold)).foregroundStyle(AppTheme.statusOrange)
                }
            }
        }
        .buttonStyle(.plain)
        .dashboardCard(cornerRadius: 14, padding: 10)
        .listRowSeparator(.hidden)
        .listRowBackground(Color.clear)
        .listRowInsets(EdgeInsets(top: 4, leading: 20, bottom: 4, trailing: 20))
    }

    private func statusPill(_ status: RequestStatus) -> some View {
        Text(status.displayName)
            .font(.caption2.weight(.semibold))
            .padding(.horizontal, 9)
            .padding(.vertical, 3)
            .foregroundStyle(.white)
            .background(Capsule().fill(statusColor(status)))
    }

    private func statusColor(_ status: RequestStatus) -> Color {
        switch status {
        case .completed: return AppTheme.statusGreen
        case .canceled: return AppTheme.statusRed
        case .pending: return AppTheme.statusOrange
        default: return AppTheme.statusBlue
        }
    }
}
