import SwiftUI

struct AdminLogsView: View {
    @Environment(SessionManager.self) private var session
    @State private var viewModel: AdminLogsViewModel?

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
        .navigationTitle("Logs")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if let viewModel {
                ToolbarItem(placement: .primaryAction) {
                    logsTabMenu(viewModel)
                }
            }
        }
        .task {
            if viewModel == nil {
                viewModel = AdminLogsViewModel(client: session.apiClient)
            }
            await viewModel?.load()
        }
    }

    @ViewBuilder
    private func content(_ viewModel: AdminLogsViewModel) -> some View {
        @Bindable var viewModel = viewModel

        List {
            if let errorMessage = viewModel.errorMessage {
                Label(errorMessage, systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(AppTheme.statusRed)
                    .listRowSeparator(.hidden)
                    .listRowBackground(Color.clear)
            }

            switch viewModel.selectedTab {
            case .system:
                ForEach(viewModel.systemLogs) { log in
                    systemLogRow(log)
                        .dashboardCard(cornerRadius: 16, padding: 12)
                        .listRowSeparator(.hidden)
                        .listRowBackground(Color.clear)
                        .listRowInsets(EdgeInsets(top: 4, leading: 20, bottom: 4, trailing: 20))
                }
            case .email:
                ForEach(viewModel.emailLogs) { log in
                    emailLogRow(log)
                        .dashboardCard(cornerRadius: 16, padding: 12)
                        .listRowSeparator(.hidden)
                        .listRowBackground(Color.clear)
                        .listRowInsets(EdgeInsets(top: 4, leading: 20, bottom: 4, trailing: 20))
                }
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .refreshable { await viewModel.load() }
        .onChange(of: viewModel.selectedTab) { _, _ in
            Task { await viewModel.load() }
        }
    }

    private func logsTabMenu(_ viewModel: AdminLogsViewModel) -> some View {
        @Bindable var viewModel = viewModel
        return Menu {
            Picker("Type de logs", selection: $viewModel.selectedTab) {
                ForEach(AdminLogsViewModel.Tab.allCases) { tab in
                    Text(tab.rawValue).tag(tab)
                }
            }
        } label: {
            Label("Filtrer", systemImage: "line.3.horizontal.decrease.circle")
        }
    }

    private func systemLogRow(_ log: AdminLogEntry) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(log.actionDisplayName).font(.subheadline.weight(.medium)).foregroundStyle(AppTheme.textPrimary)
                Spacer()
                Text(log.createdAt.formatted(.relative(presentation: .named)))
                    .font(.caption2)
                    .foregroundStyle(AppTheme.textTertiary)
            }
            if let requestTitle = log.requestTitle {
                Text(requestTitle).font(.caption).foregroundStyle(AppTheme.textSecondary)
            }
            HStack(spacing: 4) {
                Text("par \(log.adminUsername)")
                if let targetUser = log.targetUser {
                    Text("→ \(targetUser)")
                }
            }
            .font(.caption2)
            .foregroundStyle(AppTheme.textTertiary)
        }
    }

    private func emailLogRow(_ log: EmailLogEntry) -> some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 4) {
                Text(log.subject).font(.subheadline.weight(.medium)).foregroundStyle(AppTheme.textPrimary).lineLimit(1)
                Text(log.to).font(.caption).foregroundStyle(AppTheme.textSecondary)
                Text(log.sentAt.formatted(.relative(presentation: .named)))
                    .font(.caption2)
                    .foregroundStyle(AppTheme.textTertiary)
            }
            Spacer()
            statusPill(log.status)
        }
    }

    private func statusPill(_ status: String) -> some View {
        let color: Color = ["delivered", "opened", "clicked", "sent"].contains(status)
            ? AppTheme.statusGreen
            : (status == "failed" || status == "bounced" ? AppTheme.statusRed : AppTheme.textTertiary)
        return Text(status)
            .font(.caption2.weight(.semibold))
            .padding(.horizontal, 9)
            .padding(.vertical, 3)
            .foregroundStyle(.white)
            .background(Capsule().fill(color))
    }
}
