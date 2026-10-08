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
                ForEach(groupedByDay(viewModel.systemLogs, date: { $0.createdAt }), id: \.day) { group in
                    Section {
                        ForEach(group.items) { log in
                            systemLogRow(log)
                                .dashboardCard(cornerRadius: 16, padding: 12)
                                .listRowSeparator(.hidden)
                                .listRowBackground(Color.clear)
                                .listRowInsets(EdgeInsets(top: 4, leading: 20, bottom: 4, trailing: 20))
                        }
                    } header: {
                        dayHeader(group.label)
                    }
                }
            case .email:
                ForEach(groupedByDay(viewModel.emailLogs, date: { $0.sentAt }), id: \.day) { group in
                    Section {
                        ForEach(group.items) { log in
                            emailLogRow(log)
                                .dashboardCard(cornerRadius: 16, padding: 12)
                                .listRowSeparator(.hidden)
                                .listRowBackground(Color.clear)
                                .listRowInsets(EdgeInsets(top: 4, leading: 20, bottom: 4, trailing: 20))
                        }
                    } header: {
                        dayHeader(group.label)
                    }
                }
            case .downloads:
                ForEach(groupedByDay(viewModel.downloadLogs, date: { $0.createdAt }), id: \.day) { group in
                    Section {
                        ForEach(group.items) { log in
                            downloadLogRow(log)
                                .dashboardCard(cornerRadius: 16, padding: 12)
                                .listRowSeparator(.hidden)
                                .listRowBackground(Color.clear)
                                .listRowInsets(EdgeInsets(top: 4, leading: 20, bottom: 4, trailing: 20))
                                .onAppear {
                                    if log.id == viewModel.downloadLogs.last?.id {
                                        Task { await viewModel.loadMoreDownloadLogsIfNeeded() }
                                    }
                                }
                        }
                    } header: {
                        dayHeader(group.label)
                    }
                }
                if viewModel.isLoadingMoreDownloadLogs {
                    HStack {
                        Spacer()
                        ProgressView().tint(AppTheme.brand)
                        Spacer()
                    }
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)
                }
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .refreshable { await viewModel.load() }
        .onChange(of: viewModel.selectedTab) { _, _ in
            Task { await viewModel.load() }
        }
        .onChange(of: viewModel.downloadConnectorFilter) { _, _ in Task { await viewModel.load() } }
        .onChange(of: viewModel.downloadSuccessFilter) { _, _ in Task { await viewModel.load() } }
        .onChange(of: viewModel.downloadSearchModeFilter) { _, _ in Task { await viewModel.load() } }
    }

    private func logsTabMenu(_ viewModel: AdminLogsViewModel) -> some View {
        @Bindable var viewModel = viewModel
        return Menu {
            Picker("Type de logs", selection: $viewModel.selectedTab) {
                ForEach(AdminLogsViewModel.Tab.allCases) { tab in
                    Text(tab.rawValue).tag(tab)
                }
            }

            if viewModel.selectedTab == .downloads {
                Divider()
                Picker("Connecteur", selection: $viewModel.downloadConnectorFilter) {
                    Text("Tous").tag(String?.none)
                    Text("Valentine").tag(String?.some("valentine"))
                    Text("Anna's Archive").tag(String?.some("annasarchive"))
                    Text("Fourtoutici").tag(String?.some("fourtoutici"))
                    Text("Ultim-Zone").tag(String?.some("ultimzone"))
                    Text("Prowlarr").tag(String?.some("prowlarr"))
                    Text("Manuel").tag(String?.some("manual"))
                }
                Picker("Résultat", selection: $viewModel.downloadSuccessFilter) {
                    Text("Tous").tag(Bool?.none)
                    Text("Réussis").tag(Bool?.some(true))
                    Text("Échoués").tag(Bool?.some(false))
                }
                Picker("Mode de recherche", selection: $viewModel.downloadSearchModeFilter) {
                    Text("Tous").tag(String?.none)
                    Text("Recherche détaillée").tag(String?.some("detailed"))
                    Text("Directe (Valentine)").tag(String?.some("direct-valentine"))
                    Text("Directe (Fourtoutici)").tag(String?.some("direct-fourtoutici"))
                    Text("Directe (Prowlarr)").tag(String?.some("direct-prowlarr"))
                    Text("Manuelle (admin)").tag(String?.some("admin-manual"))
                }
            }
        } label: {
            Label(
                "Filtrer",
                systemImage: viewModel.selectedTab == .downloads
                    && (viewModel.downloadConnectorFilter != nil || viewModel.downloadSuccessFilter != nil || viewModel.downloadSearchModeFilter != nil)
                    ? "line.3.horizontal.decrease.circle.fill" : "line.3.horizontal.decrease.circle"
            )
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

    private func downloadLogRow(_ log: DownloadLogEntry) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(log.title.isEmpty ? "Sans titre" : log.title)
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(AppTheme.textPrimary)
                        .lineLimit(1)
                    if !log.author.isEmpty {
                        Text(log.author).font(.caption).foregroundStyle(AppTheme.textSecondary)
                    }
                }
                Spacer()
                Text(log.success ? "Réussi" : "Échoué")
                    .font(.caption2.weight(.semibold))
                    .padding(.horizontal, 9)
                    .padding(.vertical, 3)
                    .foregroundStyle(.white)
                    .background(Capsule().fill(log.success ? AppTheme.statusGreen : AppTheme.statusRed))
            }

            if let error = log.error, !error.isEmpty {
                Text(error).font(.caption2).foregroundStyle(AppTheme.statusRed).lineLimit(2)
            }

            HStack(spacing: 4) {
                Text(log.connectorDisplayName)
                Text("·")
                Text(log.searchModeDisplayName)
                Text("·")
                Text(log.username.isEmpty ? "auto" : log.username)
                Spacer()
                Text(log.createdAt.formatted(.relative(presentation: .named)))
            }
            .font(.caption2)
            .foregroundStyle(AppTheme.textTertiary)
        }
    }

    // MARK: Day grouping — same pattern as `RequestListView`/`NotificationsView`

    private struct DayGroup<T> {
        let day: Date
        let label: String
        let items: [T]
    }

    /// `date` returning `nil` (only possible for types with an optional date field) buckets
    /// that item under `.distantPast`, labeled "Date inconnue", rather than dropping it.
    private func groupedByDay<T>(_ items: [T], date: (T) -> Date?) -> [DayGroup<T>] {
        let calendar = Calendar.current
        let grouped = Dictionary(grouping: items) { calendar.startOfDay(for: date($0) ?? .distantPast) }
        return grouped.keys.sorted(by: >).map { day in
            DayGroup(day: day, label: dayLabel(for: day), items: grouped[day] ?? [])
        }
    }

    private func dayLabel(for day: Date) -> String {
        guard day > .distantPast else { return "Date inconnue" }
        let calendar = Calendar.current
        if calendar.isDateInToday(day) { return "Aujourd'hui" }
        if calendar.isDateInYesterday(day) { return "Hier" }
        return day.formatted(.dateTime.weekday(.wide).day().month(.wide))
    }

    private func dayHeader(_ label: String) -> some View {
        Text(label)
            .font(.caption.weight(.semibold))
            .foregroundStyle(AppTheme.textTertiary)
            .textCase(nil)
    }
}
