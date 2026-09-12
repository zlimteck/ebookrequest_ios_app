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
        List {
            if let errorMessage = viewModel.errorMessage {
                Label(errorMessage, systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(AppTheme.statusRed)
                    .listRowSeparator(.hidden)
                    .listRowBackground(Color.clear)
            }

            if viewModel.items.isEmpty && !viewModel.isLoading {
                ContentUnavailableView(
                    "Aucune notification",
                    systemImage: "bell",
                    description: Text("Les événements des 7 derniers jours apparaîtront ici.")
                )
                .listRowSeparator(.hidden)
                .listRowBackground(Color.clear)
            } else {
                ForEach(viewModel.items) { item in
                    NotificationRow(item: item)
                        .contentShape(.rect)
                        .dashboardCard(cornerRadius: 16, padding: 12)
                        .listRowSeparator(.hidden)
                        .listRowBackground(Color.clear)
                        .listRowInsets(EdgeInsets(top: 4, leading: 20, bottom: 4, trailing: 20))
                        .onTapGesture {
                            Task {
                                await viewModel.markSeen(item)
                                await session.refreshUnseenNotificationsCount()
                            }
                        }
                }
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .refreshable {
            await viewModel.load()
            await session.refreshUnseenNotificationsCount()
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
            }
        }
        .opacity(item.seen ? 0.7 : 1)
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
