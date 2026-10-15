import SwiftUI

struct AdminHomeView: View {
    @Environment(SessionManager.self) private var session
    @Environment(\.dismiss) private var dismiss
    @State private var viewModel: AdminHomeViewModel?
    /// Set (with `path`) when opened via a "user commented" admin push — auto-pushes straight to
    /// "Toutes les demandes" so `AdminRequestsListView` can finish the deep link once its own
    /// list has loaded (see its `pendingRequestId`/`path`, same pattern).
    var pendingRequestId: Binding<String?> = .constant(nil)
    var path: Binding<NavigationPath> = .constant(NavigationPath())

    private static let mainDestinations: [AdminDestination] = [.dashboard, .requests, .users]
    private static let settingsDestinations: [AdminDestination] = [.connectors, .relay, .files, .backup, .bookStorage, .logs, .invitations, .updates]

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
        .task {
            if viewModel == nil {
                viewModel = AdminHomeViewModel(client: session.apiClient)
            }
            await viewModel?.load()
            if pendingRequestId.wrappedValue != nil {
                path.wrappedValue.append(AdminDestination.requests)
            }
        }
        .navigationDestination(for: AdminDestination.self) { destination in
            Group {
                switch destination {
                case .dashboard:
                    AdminDashboardView()
                case .requests:
                    AdminRequestsListView(pendingRequestId: pendingRequestId, path: path)
                case .users:
                    AdminUsersListView()
                case .connectors:
                    ConnectorsView()
                case .relay:
                    RelayAdminView()
                case .files:
                    FileManagerView()
                case .backup:
                    BackupView()
                case .bookStorage:
                    BookStorageView()
                case .logs:
                    AdminLogsView()
                case .invitations:
                    InvitationsView()
                case .updates:
                    UpdatesView()
                }
            }
            .safeAreaInset(edge: .top) {
                if let explanation = badgeExplanation(for: destination) {
                    Text(explanation)
                        .font(.caption)
                        .foregroundStyle(AppTheme.textSecondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 8)
                        .background(AppTheme.cardFill)
                }
            }
        }
    }

    private func badgeExplanation(for destination: AdminDestination) -> String? {
        guard let viewModel else { return nil }
        switch destination {
        case .requests:
            var parts: [String] = []
            if viewModel.pendingRequestsCount > 0 {
                parts.append("\(viewModel.pendingRequestsCount) en attente")
            }
            if viewModel.reportedRequestsCount > 0 {
                parts.append("\(viewModel.reportedRequestsCount) signalée(s)")
            }
            return parts.isEmpty ? nil : parts.joined(separator: " · ")
        case .connectors:
            guard viewModel.unhealthyConnectorsCount > 0 else { return nil }
            return "\(viewModel.unhealthyConnectorsCount) service(s) indisponible(s)"
        case .relay:
            guard viewModel.relayPendingCount > 0 else { return nil }
            return "\(viewModel.relayPendingCount) demande(s) d'accès en attente"
        case .updates:
            return viewModel.updateAvailable ? "Nouvelle version disponible" : nil
        default:
            return nil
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
                        countBadge(count(for: destination))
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

    private func count(for destination: AdminDestination) -> Int {
        guard let viewModel else { return 0 }
        switch destination {
        case .requests: return viewModel.pendingRequestsCount + viewModel.reportedRequestsCount
        case .connectors: return viewModel.unhealthyConnectorsCount
        case .relay: return viewModel.relayPendingCount
        case .updates: return viewModel.updateAvailable ? 1 : 0
        default: return 0
        }
    }

    @ViewBuilder
    private func countBadge(_ count: Int) -> some View {
        if count > 0 {
            Text("\(count)")
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.white)
                .padding(.horizontal, 7)
                .padding(.vertical, 2)
                .background(AppTheme.statusRed, in: Capsule())
        }
    }
}

enum AdminDestination: String, Identifiable, Hashable {
    case dashboard, requests, users, invitations, logs, connectors, relay, files, backup, bookStorage, updates

    var id: String { rawValue }

    var title: String {
        switch self {
        case .dashboard: return "Tableau de bord"
        case .requests: return "Toutes les demandes"
        case .users: return "Utilisateurs"
        case .invitations: return "Invitations"
        case .logs: return "Logs"
        case .connectors: return "Connecteurs & réglages"
        case .relay: return "Gestion du relais push"
        case .files: return "Gestionnaire de fichiers"
        case .backup: return "Sauvegarde"
        case .bookStorage: return "Stockage des ebooks"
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
        case .relay: return "network"
        case .files: return "folder.fill"
        case .backup: return "externaldrive.badge.icloud"
        case .bookStorage: return "externaldrive.connected.to.line.below"
        case .updates: return "arrow.triangle.2.circlepath.circle"
        }
    }
}
