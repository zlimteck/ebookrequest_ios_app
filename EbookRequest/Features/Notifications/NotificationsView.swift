import SwiftUI

struct NotificationsView: View {
    @Environment(SessionManager.self) private var session
    @State private var viewModel: NotificationsViewModel?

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
        .navigationTitle(AppSection.notifications.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if let viewModel {
                ToolbarItem(placement: .primaryAction) {
                    readFilterMenu(viewModel)
                }
            }
        }
        .task {
            if viewModel == nil {
                viewModel = NotificationsViewModel(client: session.apiClient)
            }
            await viewModel?.load()
            await session.refreshUnseenNotificationsCount()
        }
    }

    @ViewBuilder
    private func content(_ viewModel: NotificationsViewModel) -> some View {
        @Bindable var viewModel = viewModel

        List {
            if let errorMessage = viewModel.errorMessage {
                Label(errorMessage, systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(AppTheme.statusRed)
                    .listRowSeparator(.hidden)
                    .listRowBackground(Color.clear)
            }

            if viewModel.filteredItems.isEmpty && !viewModel.isLoading {
                ContentUnavailableView(
                    "Aucune notification",
                    systemImage: "bell",
                    description: Text("Les événements des 7 derniers jours apparaîtront ici.")
                )
                .listRowSeparator(.hidden)
                .listRowBackground(Color.clear)
            } else {
                ForEach(groupedItems(viewModel.filteredItems), id: \.day) { group in
                    Section {
                        ForEach(group.items) { item in
                            // `Button`, not `.onTapGesture` — a plain tap gesture on a
                            // non-interactive container doesn't reliably pick up VoiceOver's
                            // double-tap activation and never gets the "button" trait, so
                            // VoiceOver users couldn't mark a notification seen at all.
                            Button {
                                Task {
                                    await viewModel.markSeen(item)
                                    await session.refreshUnseenNotificationsCount()
                                }
                            } label: {
                                NotificationRow(item: item)
                                    .contentShape(.rect)
                            }
                            .buttonStyle(.plain)
                            .dashboardCard(cornerRadius: 16, padding: 12)
                            .listRowSeparator(.hidden)
                            .listRowBackground(Color.clear)
                            .listRowInsets(EdgeInsets(top: 4, leading: 20, bottom: 4, trailing: 20))
                        }
                    } header: {
                        Text(group.label)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(AppTheme.textTertiary)
                            .textCase(nil)
                    }
                }
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .searchable(text: $viewModel.searchText, placement: .navigationBarDrawer(displayMode: .always), prompt: "Titre ou message")
        .refreshable {
            await viewModel.load()
            await session.refreshUnseenNotificationsCount()
        }
    }

    private struct NotificationGroup {
        let day: Date
        let label: String
        let items: [NotificationItem]
    }

    /// Items with no `date` at all (server sends it as optional) fall into their own trailing
    /// "Date inconnue" bucket via `.distantPast`, rather than being dropped or crashing the
    /// grouping — same day-bucketing approach as `RequestListView.groupedRequests`.
    private func groupedItems(_ items: [NotificationItem]) -> [NotificationGroup] {
        let calendar = Calendar.current
        let grouped = Dictionary(grouping: items) { calendar.startOfDay(for: $0.date ?? .distantPast) }
        return grouped.keys.sorted(by: >).map { day in
            NotificationGroup(day: day, label: dayLabel(for: day), items: grouped[day] ?? [])
        }
    }

    private func dayLabel(for day: Date) -> String {
        guard day > .distantPast else { return "Date inconnue" }
        let calendar = Calendar.current
        if calendar.isDateInToday(day) { return "Aujourd'hui" }
        if calendar.isDateInYesterday(day) { return "Hier" }
        return day.formatted(.dateTime.weekday(.wide).day().month(.wide))
    }

    private func readFilterMenu(_ viewModel: NotificationsViewModel) -> some View {
        @Bindable var viewModel = viewModel
        return Menu {
            Picker("Statut", selection: $viewModel.readFilter) {
                ForEach(NotificationReadFilter.allCases) { filter in
                    Text(filter.displayName).tag(filter)
                }
            }
        } label: {
            Label(
                "Filtrer",
                systemImage: viewModel.readFilter == .all ? "line.3.horizontal.decrease.circle" : "line.3.horizontal.decrease.circle.fill"
            )
        }
    }
}

private struct NotificationRow: View {
    let item: NotificationItem

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: item.symbolName)
                .font(.title3)
                .foregroundStyle(tint)
                .frame(width: 28)

            VStack(alignment: .leading, spacing: 4) {
                Text(item.title)
                    .font(.subheadline.weight(item.seen ? .regular : .semibold))
                    .foregroundStyle(AppTheme.textPrimary)
                if !item.subtitle.isEmpty {
                    Text(item.subtitle)
                        .font(.footnote)
                        .foregroundStyle(AppTheme.textSecondary)
                        .lineLimit(2)
                }
                if let date = item.date {
                    Text(date.formatted(.relative(presentation: .named)))
                        .font(.caption2)
                        .foregroundStyle(AppTheme.textTertiary)
                }
            }

            Spacer()

            if !item.seen {
                Circle()
                    .fill(AppTheme.brand)
                    .frame(width: 8, height: 8)
                    // No accessible text of its own — the row-level label below covers "non lu".
                    .accessibilityHidden(true)
            }
        }
        .opacity(item.seen ? 0.7 : 1)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(item.seen ? Text(item.title) : Text("Non lu : \(item.title)"))
    }

    private var tint: Color {
        switch item.type {
        case "completed", "request_completed", "resolved": return AppTheme.statusGreen
        case "canceled": return AppTheme.textSecondary
        case "adminComment": return AppTheme.statusOrange
        case "deleted": return AppTheme.statusRed
        default: return AppTheme.brand
        }
    }
}
