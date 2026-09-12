import SwiftUI

struct AdminHomeView: View {
    @Environment(SessionManager.self) private var session
    @Environment(\.dismiss) private var dismiss

    private static let mainDestinations: [AdminDestination] = [.dashboard, .requests, .users]
    private static let settingsDestinations: [AdminDestination] = [.connectors, .logs, .invitations, .updates]

    var body: some View {
        ZStack {
            DashboardBackground()

            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    section(Self.mainDestinations)
                    section(Self.settingsDestinations)
                }
                .padding(20)
            }
        }
        .navigationTitle(AppSection.admin.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Fermer") { dismiss() }
            }
        }
        .navigationDestination(for: AdminDestination.self) { destination in
            switch destination {
            case .dashboard:
                AdminDashboardView()
            case .requests:
                AdminRequestsListView()
            case .users:
                AdminUsersListView()
            case .connectors:
                ConnectorsView()
            case .logs:
                AdminLogsView()
            case .invitations:
                InvitationsView()
            case .updates:
                UpdatesView()
            }
        }
    }

    private func section(_ destinations: [AdminDestination]) -> some View {
        VStack(spacing: 0) {
            ForEach(destinations) { destination in
                NavigationLink(value: destination) {
                    HStack(spacing: 12) {
                        Image(systemName: destination.symbolName)
                            .font(.body.weight(.medium))
                            .foregroundStyle(AppTheme.brand)
                            .frame(width: 24)
                        Text(destination.title)
                            .foregroundStyle(AppTheme.textPrimary)
                        Spacer()
                        Image(systemName: "chevron.right")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(AppTheme.textTertiary)
                    }
                    .padding(.vertical, 12)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)

                if destination.id != destinations.last?.id {
                    Divider().overlay(AppTheme.cardBorder)
                }
            }
        }
        .dashboardCard(cornerRadius: 18, padding: 16)
    }
}

enum AdminDestination: String, Identifiable, Hashable {
    case dashboard, requests, users, invitations, logs, connectors, updates

    var id: String { rawValue }

    var title: String {
        switch self {
        case .dashboard: return "Tableau de bord"
        case .requests: return "Toutes les demandes"
        case .users: return "Utilisateurs"
        case .invitations: return "Invitations"
        case .logs: return "Logs"
        case .connectors: return "Connecteurs & réglages"
        case .updates: return "Mises à jour"
        }
    }

    var symbolName: String {
        switch self {
        case .dashboard: return "chart.bar.fill"
        case .requests: return "list.bullet.rectangle"
        case .users: return "person.2.fill"
        case .invitations: return "envelope.badge"
        case .logs: return "doc.text.magnifyingglass"
        case .connectors: return "puzzlepiece.extension"
        case .updates: return "arrow.triangle.2.circlepath.circle"
        }
    }
}
