import SwiftUI

struct RequestListView: View {
    @Environment(SessionManager.self) private var session
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @State private var viewModel: RequestListViewModel?
    @State private var isPresentingNewRequest = false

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
        .navigationTitle(AppSection.requests.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if let viewModel {
                ToolbarItem(placement: .primaryAction) {
                    statusFilterMenu(viewModel)
                }
            }
            ToolbarItem(placement: .primaryAction) {
                Button {
                    isPresentingNewRequest = true
                } label: {
                    Label("Nouvelle demande", systemImage: "plus")
                }
            }
        }
        .sheet(isPresented: $isPresentingNewRequest) {
            NavigationStack {
                NewRequestView(onCreated: {
                    isPresentingNewRequest = false
                    Task { await viewModel?.load() }
                })
            }
        }
        .task {
            if viewModel == nil {
                viewModel = RequestListViewModel(client: session.apiClient)
            }
            await viewModel?.load()
        }
        .onReceive(NotificationCenter.default.publisher(for: .presentNewRequest)) { _ in
            isPresentingNewRequest = true
        }
    }

    @ViewBuilder
    private func content(_ viewModel: RequestListViewModel) -> some View {
        @Bindable var viewModel = viewModel

        List {
            if viewModel.quota != nil || horizontalSizeClass == .compact {
                Section {
                    if let quota = viewModel.quota {
                        QuotaBanner(quota: quota)
                    }
                    if horizontalSizeClass == .compact {
                        recommendationsLink
                    }
                }
                .listRowSeparator(.hidden)
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets(top: 4, leading: 20, bottom: 4, trailing: 20))
            }

            if let errorMessage = viewModel.errorMessage {
                Label(errorMessage, systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(AppTheme.statusRed)
                    .listRowSeparator(.hidden)
                    .listRowBackground(Color.clear)
            }

            if viewModel.filteredRequests.isEmpty && !viewModel.isLoading {
                ContentUnavailableView(
                    "Aucune demande",
                    systemImage: "list.bullet.rectangle",
                    description: Text("Créez votre première demande avec le bouton +.")
                )
                .listRowSeparator(.hidden)
                .listRowBackground(Color.clear)
            } else {
                ForEach(groupedRequests(viewModel.filteredRequests), id: \.day) { group in
                    Section {
                        ForEach(group.requests) { request in
                            NavigationLink(value: request) {
                                DashboardRequestRow(request: request)
                            }
                            .dashboardCard(cornerRadius: 16, padding: 12)
                            .listRowSeparator(.hidden)
                            .listRowBackground(Color.clear)
                            .listRowInsets(EdgeInsets(top: 4, leading: 20, bottom: 4, trailing: 20))
                            .swipeActions(edge: .trailing) {
                                if request.status == .pending || request.status == .canceled {
                                    Button(role: .destructive) {
                                        Task { await viewModel.delete(request) }
                                    } label: {
                                        Label("Supprimer", systemImage: "trash")
                                    }
                                }
                            }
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
        .searchable(text: $viewModel.searchText, placement: .navigationBarDrawer(displayMode: .always), prompt: "Titre ou auteur")
        .refreshable { await viewModel.load() }
        .navigationDestination(for: BookRequest.self) { request in
            RequestDetailView(request: request, client: session.apiClient)
        }
    }

    private struct RequestGroup {
        let day: Date
        let label: String
        let requests: [BookRequest]
    }

    private func groupedRequests(_ requests: [BookRequest]) -> [RequestGroup] {
        let calendar = Calendar.current
        let grouped = Dictionary(grouping: requests) { calendar.startOfDay(for: $0.createdAt) }
        return grouped.keys.sorted(by: >).map { day in
            RequestGroup(day: day, label: dayLabel(for: day), requests: grouped[day] ?? [])
        }
    }

    private func dayLabel(for day: Date) -> String {
        let calendar = Calendar.current
        if calendar.isDateInToday(day) { return "Aujourd'hui" }
        if calendar.isDateInYesterday(day) { return "Hier" }
        return day.formatted(.dateTime.weekday(.wide).day().month(.wide))
    }

    private func statusFilterMenu(_ viewModel: RequestListViewModel) -> some View {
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
    }

    /// Only shown on iPhone: `.recommendations` is left out of the compact tab bar to
    /// avoid tripping iOS's "More" overflow (see `RootView`), so it needs another entry
    /// point there. On iPad it's already reachable directly from the full sidebar.
    private var recommendationsLink: some View {
        NavigationLink {
            RecommendationsView()
        } label: {
            HStack(spacing: 6) {
                Image(systemName: "sparkles")
                    .foregroundStyle(AppTheme.brand)
                Text("Recommandations IA")
                    .foregroundStyle(AppTheme.textPrimary)
                Spacer()
            }
            .font(.subheadline.weight(.medium))
        }
        .buttonStyle(.plain)
        .dashboardCard(cornerRadius: 20)
    }
}
