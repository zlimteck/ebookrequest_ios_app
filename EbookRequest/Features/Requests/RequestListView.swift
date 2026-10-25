import SwiftUI

struct RequestListView: View {
    @Environment(SessionManager.self) private var session
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Binding var path: NavigationPath
    /// Set when a widget tap arrives before `viewModel.requests` has loaded — applied right
    /// after `load()` finishes.
    @State private var pendingOpenRequestId: String?
    /// Set only via `.continueReadingHandoff` — read once by `.navigationDestination(for:)` when
    /// it builds `RequestDetailView` for this specific request, never cleared afterward (a
    /// pointless no-op either way: it only ever matches the one id it was set to, so a later push
    /// of a *different* request harmlessly fails the equality check on its own).
    @State private var autoOpenReaderRequestId: String?
    @State private var viewModel: RequestListViewModel?
    @State private var isPresentingNewRequest = false
    /// Set right before presenting the sheet, from the empty-search-results "Créer une demande"
    /// button — lets `NewRequestView` start pre-filled with what was already typed in the search
    /// bar instead of making the user retype it. The plain toolbar "+" button resets it to empty.
    @State private var newRequestInitialQuery = ""
    /// Forces a fresh `NewRequestView` identity on every presentation — without this, reopening
    /// the sheet after it's already been opened once in this screen's lifetime can reuse the
    /// previous `NewRequestView`'s own `@State private var viewModel` (already non-nil), whose
    /// `.task { if viewModel == nil { ... } }` guard then never re-runs, so a new
    /// `newRequestInitialQuery` never reaches it and the search field stays stuck on whatever
    /// (or nothing) was typed the first time the sheet was opened.
    @State private var newRequestSheetID = UUID()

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
                    newRequestInitialQuery = ""
                    newRequestSheetID = UUID()
                    isPresentingNewRequest = true
                } label: {
                    Label("Nouvelle demande", systemImage: "plus")
                }
            }
        }
        .sheet(isPresented: $isPresentingNewRequest) {
            NavigationStack {
                NewRequestView(initialQuery: newRequestInitialQuery, onCreated: {
                    isPresentingNewRequest = false
                    Task { await viewModel?.load() }
                })
            }
            .id(newRequestSheetID)
        }
        .task {
            if viewModel == nil {
                viewModel = RequestListViewModel(client: session.apiClient)
            }
            await viewModel?.load()
            pushPendingRequestIfNeeded()
        }
        .onReceive(NotificationCenter.default.publisher(for: .presentNewRequest)) { _ in
            isPresentingNewRequest = true
        }
        .onReceive(NotificationCenter.default.publisher(for: .openRequest)) { notification in
            guard let requestId = notification.object as? String else { return }
            pendingOpenRequestId = requestId
            pushPendingRequestIfNeeded()
        }
        .onReceive(NotificationCenter.default.publisher(for: .continueSearchHandoff)) { notification in
            guard let query = notification.object as? String else { return }
            newRequestInitialQuery = query
            newRequestSheetID = UUID()
            isPresentingNewRequest = true
        }
        .onReceive(NotificationCenter.default.publisher(for: .continueReadingHandoff)) { notification in
            guard let requestId = notification.object as? String else { return }
            autoOpenReaderRequestId = requestId
            pendingOpenRequestId = requestId
            pushPendingRequestIfNeeded()
        }
    }

    @ViewBuilder
    private func content(_ viewModel: RequestListViewModel) -> some View {
        @Bindable var viewModel = viewModel

        List {
            if viewModel.isShowingCachedData, let updatedAt = viewModel.cacheUpdatedAt {
                OfflineBanner(updatedAt: updatedAt)
                    .listRowSeparator(.hidden)
                    .listRowBackground(Color.clear)
            }

            if viewModel.quota != nil || viewModel.valentineQuota != nil || horizontalSizeClass == .compact {
                Section {
                    if viewModel.quota != nil || viewModel.valentineQuota != nil {
                        quotaCard(quota: viewModel.quota, valentineQuota: viewModel.valentineQuota)
                    }
                    if horizontalSizeClass == .compact {
                        recommendationsLink
                    }
                    upcomingReleasesLink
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
                emptyState(viewModel)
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
                                    .tint(AppTheme.statusRed)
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
            RequestDetailView(request: request, client: session.apiClient, autoOpenReader: request.id == autoOpenReaderRequestId)
        }
    }

    /// The plain "no requests at all" message was shown verbatim even while a search was active,
    /// claiming there were no requests when really the account just had none matching the typed
    /// text — user feedback: "le texte est faux car on a déjà fait des demandes juste pas pour ce
    /// livre là". While searching, name the actual search text and offer creating a request for
    /// it directly (pre-filled, see `newRequestInitialQuery`) instead of sending back to the "+"
    /// button to retype it.
    @ViewBuilder
    private func emptyState(_ viewModel: RequestListViewModel) -> some View {
        let query = viewModel.searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        if query.isEmpty {
            ContentUnavailableView(
                "Aucune demande",
                systemImage: "list.bullet.rectangle",
                description: Text("Créez votre première demande avec le bouton +.")
            )
        } else if viewModel.searchMatchesHiddenByStatusFilter {
            // A matching request exists, just not under the currently selected status — offering
            // "Créer une demande" here would risk creating a duplicate of something that already
            // exists. Clearing the filter is the correct fix, not pre-filling a new request.
            VStack(spacing: 16) {
                ContentUnavailableView(
                    "Masquée par le filtre",
                    systemImage: "line.3.horizontal.decrease.circle",
                    description: Text("Une demande correspond à « \(query) », mais pas au statut sélectionné.")
                )
                Button {
                    viewModel.statusFilter = nil
                } label: {
                    Text("Afficher toutes les demandes")
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .tint(AppTheme.brand)
            }
            .padding(.horizontal)
        } else {
            VStack(spacing: 16) {
                WrappingContentUnavailableView(
                    title: "Aucune demande pour « \(query) »",
                    systemImage: "list.bullet.rectangle",
                    description: "Aucune de vos demandes ne correspond à cette recherche."
                )
                Button {
                    newRequestInitialQuery = query
                    newRequestSheetID = UUID()
                    isPresentingNewRequest = true
                } label: {
                    Text("Créer une demande pour « \(query) »")
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .tint(AppTheme.brand)
            }
            .padding(.horizontal)
        }
    }

    private func pushPendingRequestIfNeeded() {
        guard let requestId = pendingOpenRequestId,
              let request = viewModel?.requests.first(where: { $0.id == requestId }) else { return }
        pendingOpenRequestId = nil
        path.append(request)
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

    /// Issue #52, global/user-agnostic discovery content — same entry-point treatment as
    /// `recommendationsLink` right above (iPhone only, iPad reaches it elsewhere... except there
    /// is no sidebar tab for this one, so it's always shown, iPad included, until/unless a
    /// dedicated nav spot is added).
    private var upcomingReleasesLink: some View {
        NavigationLink {
            UpcomingReleasesView()
        } label: {
            HStack(spacing: 6) {
                Image(systemName: "calendar.badge.clock")
                    .foregroundStyle(AppTheme.brand)
                Text("Prochaines sorties")
                    .foregroundStyle(AppTheme.textPrimary)
                Spacer()
            }
            .font(.subheadline.weight(.medium))
        }
        .buttonStyle(.plain)
        .dashboardCard(cornerRadius: 20)
    }

    /// Single card, single header ("Quota" + one icon) — `QuotaBanner` and the Valentine row
    /// used to each carry their own icon, which read as two unrelated things glued together
    /// rather than one merged quota summary. Each sub-quota is now just a label/value row
    /// (label bold-ish, value in `textSecondary`), matching `LabeledContent`-style rows used
    /// elsewhere in the app.
    private func quotaCard(quota: RequestQuota?, valentineQuota: ValentineQuota?) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 6) {
                Image(systemName: "gauge.with.dots.needle.50percent").foregroundStyle(AppTheme.brand)
                Text("Quota").foregroundStyle(AppTheme.textPrimary)
            }
            .font(.subheadline.weight(.semibold))

            if let quota {
                requestQuotaSubRow(quota)
            }

            if quota != nil && valentineQuota != nil {
                Divider().overlay(AppTheme.cardBorder)
            }

            if let valentineQuota {
                valentineQuotaSubRow(valentineQuota)
            }
        }
        .dashboardCard(cornerRadius: 20)
    }

    private func requestQuotaSubRow(_ quota: RequestQuota) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Demandes").foregroundStyle(AppTheme.textPrimary)
                Spacer()
                Text(quota.unlimited ? "Illimité" : "\(quota.used) / \(quota.limit)")
                    .foregroundStyle(AppTheme.textSecondary)
            }
            .font(.subheadline.weight(.medium))

            if !quota.unlimited {
                ProgressView(value: quota.progress)
                    .tint(quota.progress >= 1 ? AppTheme.statusRed : AppTheme.brand)
                Text("Fenêtre glissante de \(quota.days) jours")
                    .font(.caption)
                    .foregroundStyle(AppTheme.textTertiary)
            }
        }
    }

    /// Only when the shared admin account is in use and an admin has set a personal limit does
    /// `personalLimit` carry a second, indented line ("part personnelle") below the account-level
    /// value — matches the web app's merged "quota du compte + part personnelle" display.
    private func valentineQuotaSubRow(_ quota: ValentineQuota) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Valentine").foregroundStyle(AppTheme.textPrimary)
                Spacer()
                Text(Self.valentineQuotaValueText(quota))
                    .foregroundStyle(AppTheme.textSecondary)
            }
            .font(.subheadline.weight(.medium))

            if let personal = quota.personalLimit {
                if personal.unlimited {
                    Text("Ta part sur le compte partagé : illimitée")
                        .font(.caption2)
                        .foregroundStyle(AppTheme.textTertiary)
                } else {
                    ProgressView(value: personal.progress)
                        .tint(personal.progress >= 1 ? AppTheme.statusRed : AppTheme.brand)
                    Text("Ta part sur le compte partagé : \(personal.used) / \(personal.limit) sur \(personal.days) jours")
                        .font(.caption2)
                        .foregroundStyle(AppTheme.textTertiary)
                }
            }
        }
    }

    /// Prefers the server's own pre-formatted `label` (Valentine's home page tooltip text
    /// as-is, e.g. "60 téléchargements restants") — `remaining` and `total` can each be `nil`
    /// independently (this account's page only exposed a bare count, no "sur Y" total), so
    /// building a "`remaining` / `total`" string ourselves would silently drop real data
    /// whenever only one of the two came back.
    /// Bare value only ("60", "60 / 100") — no "téléchargements restants" wording, since the
    /// "Valentine" label to its left already says what it's counting. Falls back to the
    /// server's full `label` text only when neither number is available at all.
    private static func valentineQuotaValueText(_ quota: ValentineQuota) -> String {
        if let remaining = quota.remaining, let total = quota.total { return "\(remaining) / \(total)" }
        if let remaining = quota.remaining { return "\(remaining)" }
        if let label = quota.label { return label }
        return "Indisponible"
    }
}
