import SwiftUI

struct AdminDashboardView: View {
    @Environment(SessionManager.self) private var session
    @State private var viewModel: AdminDashboardViewModel?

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
        .navigationTitle("Tableau de bord")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            if viewModel == nil {
                viewModel = AdminDashboardViewModel(client: session.apiClient)
            }
            await viewModel?.load()
        }
    }

    @ViewBuilder
    private func content(_ viewModel: AdminDashboardViewModel) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                if let errorMessage = viewModel.errorMessage {
                    Label(errorMessage, systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(AppTheme.statusRed)
                }

                if let stats = viewModel.stats {
                    statsSection(stats)
                    topUsersSection(stats.topUsers)
                } else if viewModel.isLoading {
                    ProgressView().tint(AppTheme.brand).frame(maxWidth: .infinity)
                }

                healthSection(viewModel)
            }
            .padding(20)
        }
        .refreshable { await viewModel.load() }
    }

    private func statsSection(_ stats: AdminStats) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Utilisateurs").font(.headline).foregroundStyle(AppTheme.textPrimary)
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                DashboardStatTile(title: "Total", value: "\(stats.users.total)", systemImage: "person.2.fill", tint: AppTheme.brand)
                DashboardStatTile(title: "Actifs (30j)", value: "\(stats.users.active)", systemImage: "checkmark.circle.fill", tint: AppTheme.statusGreen)
                DashboardStatTile(title: "Nouveaux (30j)", value: "\(stats.users.new)", systemImage: "person.badge.plus", tint: AppTheme.statusBlue)
                DashboardStatTile(title: "Avec demandes en attente", value: "\(stats.users.withPending)", systemImage: "clock", tint: AppTheme.statusOrange)
            }

            Text("Demandes").font(.headline).foregroundStyle(AppTheme.textPrimary).padding(.top, 8)
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                DashboardStatTile(title: "Total", value: "\(stats.requests.total)", systemImage: "list.bullet.rectangle", tint: AppTheme.brand)
                DashboardStatTile(title: "En attente", value: "\(stats.requests.pending)", systemImage: "clock", tint: AppTheme.statusOrange)
                DashboardStatTile(title: "Terminées", value: "\(stats.requests.completed)", systemImage: "checkmark.circle.fill", tint: AppTheme.statusGreen)
                DashboardStatTile(title: "Signalées", value: "\(stats.requests.reported)", systemImage: "exclamationmark.triangle", tint: AppTheme.statusRed)
            }

            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("Taux de complétion").foregroundStyle(AppTheme.textPrimary)
                    Spacer()
                    Text("\(stats.requests.completionRate)%").foregroundStyle(AppTheme.textSecondary)
                }
                .font(.subheadline)
                ProgressView(value: Double(stats.requests.completionRate), total: 100)
                    .tint(AppTheme.brand)
            }
            .dashboardCard(cornerRadius: 16, padding: 14)
        }
    }

    private func topUsersSection(_ topUsers: [AdminStats.TopUser]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Top utilisateurs").font(.headline).foregroundStyle(AppTheme.textPrimary)
            VStack(spacing: 0) {
                ForEach(topUsers) { user in
                    HStack {
                        Text(user.username).foregroundStyle(AppTheme.textPrimary)
                        Spacer()
                        Text("\(user.completed)/\(user.total) complétées")
                            .font(.caption)
                            .foregroundStyle(AppTheme.textSecondary)
                    }
                    .padding(.vertical, 8)
                    if user.id != topUsers.last?.id {
                        Divider().overlay(AppTheme.cardBorder)
                    }
                }
            }
            .dashboardCard(cornerRadius: 16, padding: 16)
        }
    }

    private func healthSection(_ viewModel: AdminDashboardViewModel) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Santé des services").font(.headline).foregroundStyle(AppTheme.textPrimary)
                Spacer()
                Button {
                    Task { await viewModel.checkHealth() }
                } label: {
                    if viewModel.isCheckingHealth {
                        ProgressView().tint(.white)
                    } else {
                        Label("Vérifier", systemImage: "arrow.clockwise")
                    }
                }
                .tint(AppTheme.brand)
                .disabled(viewModel.isCheckingHealth)
            }

            if let health = viewModel.health {
                VStack(spacing: 0) {
                    ForEach(Array(health.entries.enumerated()), id: \.offset) { index, entry in
                        HStack {
                            Text(entry.name).foregroundStyle(AppTheme.textPrimary)
                            Spacer()
                            healthBadge(entry.status)
                        }
                        .padding(.vertical, 8)
                        if index != health.entries.count - 1 {
                            Divider().overlay(AppTheme.cardBorder)
                        }
                    }
                }
                .dashboardCard(cornerRadius: 16, padding: 16)
            } else {
                Text("Appuyez sur Vérifier pour tester la connexion aux services.")
                    .font(.caption)
                    .foregroundStyle(AppTheme.textSecondary)
            }
        }
    }

    @ViewBuilder
    private func healthBadge(_ status: ServiceStatus?) -> some View {
        if let status, !status.isEnabled {
            Label("Désactivé", systemImage: "minus.circle").font(.caption).foregroundStyle(AppTheme.textTertiary)
        } else if status?.isHealthy == true {
            Label("OK", systemImage: "checkmark.circle.fill").font(.caption).foregroundStyle(AppTheme.statusGreen)
        } else {
            Label("Indisponible", systemImage: "xmark.circle.fill").font(.caption).foregroundStyle(AppTheme.statusRed)
        }
    }
}
