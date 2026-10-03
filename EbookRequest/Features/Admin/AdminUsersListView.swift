import SwiftUI

struct AdminUsersListView: View {
    @Environment(SessionManager.self) private var session
    @State private var viewModel: AdminUsersViewModel?
    @State private var isPresentingCreate = false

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
        .navigationTitle("Utilisateurs")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    isPresentingCreate = true
                } label: {
                    Label("Créer un utilisateur", systemImage: "person.badge.plus")
                }
            }
        }
        .sheet(isPresented: $isPresentingCreate) {
            NavigationStack {
                AdminCreateUserView(onCreated: {
                    isPresentingCreate = false
                    Task { await viewModel?.load() }
                })
            }
        }
        .task {
            if viewModel == nil {
                viewModel = AdminUsersViewModel(client: session.apiClient)
            }
            await viewModel?.load()
        }
    }

    @ViewBuilder
    private func content(_ viewModel: AdminUsersViewModel) -> some View {
        @Bindable var viewModel = viewModel

        List {
            if let errorMessage = viewModel.errorMessage {
                Label(errorMessage, systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(AppTheme.statusRed)
                    .listRowSeparator(.hidden)
                    .listRowBackground(Color.clear)
            }

            ForEach(viewModel.filteredUsers) { user in
                NavigationLink(value: user) {
                    userRow(user)
                }
                .dashboardCard(cornerRadius: 16, padding: 12)
                .listRowSeparator(.hidden)
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets(top: 4, leading: 20, bottom: 4, trailing: 20))
                .swipeActions(edge: .trailing) {
                    Button(role: .destructive) {
                        Task { await viewModel.delete(user) }
                    } label: {
                        Label("Supprimer", systemImage: "trash")
                    }
                    .tint(AppTheme.statusRed)
                    Button {
                        Task { await viewModel.toggleActive(user) }
                    } label: {
                        Label(
                            user.isActiveResolved ? "Désactiver" : "Activer",
                            systemImage: user.isActiveResolved ? "pause.circle" : "play.circle"
                        )
                    }
                    .tint(user.isActiveResolved ? AppTheme.statusOrange : AppTheme.statusGreen)
                }
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .searchable(text: $viewModel.searchText, placement: .navigationBarDrawer(displayMode: .always), prompt: "Nom d'utilisateur ou email")
        .refreshable { await viewModel.load() }
        .navigationDestination(for: AdminUser.self) { user in
            AdminUserEditView(user: user, client: session.apiClient) { updated in
                if let index = viewModel.users.firstIndex(where: { $0.id == updated.id }) {
                    viewModel.users[index] = updated
                }
            }
        }
    }

    private func userRow(_ user: AdminUser) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text(user.username).font(.body.weight(.medium)).foregroundStyle(AppTheme.textPrimary)
                    if user.isAdmin {
                        Image(systemName: "shield.lefthalf.filled").font(.caption).foregroundStyle(AppTheme.statusOrange)
                    }
                }
                if let email = user.email, !email.isEmpty {
                    Text(email).font(.caption).foregroundStyle(AppTheme.textSecondary)
                }
            }

            Spacer()

            if !user.isActiveResolved {
                DashboardPill {
                    Text("Désactivé")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(AppTheme.statusRed)
                }
            }
        }
    }
}
