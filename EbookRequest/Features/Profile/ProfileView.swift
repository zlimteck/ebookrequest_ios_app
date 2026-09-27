import SwiftUI
import UIKit

/// The four modal screens `ProfileView` can present — a single `Identifiable` case instead of
/// one `@State private var isPresentingX: Bool` per screen, so only one can ever be presented
/// at a time by construction (as opposed to four independent `.sheet(isPresented:)` modifiers
/// on the same view, which can misbehave if two ever flipped to `true` together).
private enum ProfileSheet: Identifiable {
    case settings, admin, search, chatbot
    var id: Self { self }
}

/// Profile / home dashboard — pilot screen for the new dark dashboard design
/// (fixed dark gradient, floating cards, brand-purple accents).
struct ProfileView: View {
    @Environment(SessionManager.self) private var session
    @State private var viewModel: ProfileViewModel?
    @State private var activeSheet: ProfileSheet?
    @State private var isPresentingAchievements = false
    @State private var adminPath = NavigationPath()
    @State private var pendingAdminRequestId: String?

    var body: some View {
        ZStack {
            DashboardBackground()

            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    if let viewModel, viewModel.isShowingCachedData, let updatedAt = viewModel.cacheUpdatedAt {
                        OfflineBanner(updatedAt: updatedAt)
                    }

                    if let user = session.currentUser {
                        accountCard(user)

                        if let viewModel, let entry = viewModel.currentlyReading {
                            currentlyReadingCard(entry)
                        }

                        if let viewModel, !viewModel.recentlyRead.isEmpty {
                            recentlyReadSection(viewModel.recentlyRead)
                        }

                        statsSection

                        if viewModel?.calibreEnabled == true {
                            syncSection(
                                title: "Calibre-Web",
                                synced: viewModel?.stats?.calibreSynced ?? 0,
                                failed: viewModel?.stats?.calibreFailed ?? 0,
                                rate: viewModel?.stats?.calibreSyncRate
                            )
                        }

                        if viewModel?.hardcoverEnabled == true {
                            syncSection(
                                title: "Hardcover",
                                synced: viewModel?.stats?.hardcoverSynced ?? 0,
                                failed: viewModel?.stats?.hardcoverFailed ?? 0,
                                rate: viewModel?.stats?.hardcoverSyncRate
                            )
                        }

                        achievementsLink
                    }
                }
                .padding(20)
                .padding(.bottom, 12)
            }
        }
        .navigationTitle(AppSection.profile.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if session.currentUser?.isAdmin == true {
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        adminPath = NavigationPath()
                        activeSheet = .admin
                    } label: {
                        Label("Administration", systemImage: "shield.lefthalf.filled")
                            .labelStyle(.iconOnly)
                            .font(.system(size: 17, weight: .semibold))
                    }
                    .tint(AppTheme.statusOrange)
                }
            }
            ToolbarItem(placement: .primaryAction) {
                Button {
                    activeSheet = .settings
                } label: {
                    Label("Réglages", systemImage: "gearshape.fill")
                        .labelStyle(.iconOnly)
                        .font(.system(size: 17, weight: .semibold))
                }
            }
            ToolbarItem(placement: .primaryAction) {
                Button {
                    activeSheet = .search
                } label: {
                    Label("Rechercher", systemImage: "magnifyingglass")
                        .labelStyle(.iconOnly)
                        .font(.system(size: 17, weight: .semibold))
                }
            }
            ToolbarItem(placement: .primaryAction) {
                Button {
                    activeSheet = .chatbot
                } label: {
                    Label("Assistant", systemImage: "sparkles")
                        .labelStyle(.iconOnly)
                        .font(.system(size: 17, weight: .semibold))
                }
            }
        }
        .sheet(item: $activeSheet) { sheet in
            NavigationStack(path: $adminPath) {
                switch sheet {
                case .settings: SettingsView()
                case .admin: AdminHomeView(pendingRequestId: $pendingAdminRequestId, path: $adminPath)
                case .search: GlobalSearchView()
                case .chatbot: ChatbotView()
                }
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .openAdminRequest)) { notification in
            guard let requestId = notification.object as? String else { return }
            adminPath = NavigationPath()
            pendingAdminRequestId = requestId
            activeSheet = .admin
        }
        .navigationDestination(isPresented: $isPresentingAchievements) {
            AchievementsView()
        }
        .onReceive(NotificationCenter.default.publisher(for: .openAchievements)) { _ in
            isPresentingAchievements = true
        }
        .task {
            if viewModel == nil {
                viewModel = ProfileViewModel(client: session.apiClient)
            }
            await viewModel?.load()
            viewModel?.updateWidgetSnapshot()
        }
    }

    // MARK: Currently reading ("Now Playing" equivalent)

    private func currentlyReadingCard(_ entry: ReadingEntry) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("En cours de lecture", systemImage: "book.pages.fill")
                .font(.caption.weight(.semibold))
                .foregroundStyle(AppTheme.brand)

            HStack(spacing: 14) {
                AsyncImage(url: entry.thumbnail.secureImageURL) { phase in
                    if let image = phase.image {
                        image.resizable().aspectRatio(contentMode: .fill)
                    } else {
                        Image(systemName: "book.closed.fill").foregroundStyle(AppTheme.textTertiary)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                    }
                }
                .frame(width: 56, height: 78)
                .background(.black.opacity(0.3), in: .rect(cornerRadius: 8))
                .clipShape(.rect(cornerRadius: 8))

                VStack(alignment: .leading, spacing: 6) {
                    Text(entry.title)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(AppTheme.textPrimary)
                        .lineLimit(1)
                    Text(entry.author)
                        .font(.caption)
                        .foregroundStyle(AppTheme.textSecondary)
                        .lineLimit(1)

                    ProgressView(value: Double(entry.readingProgress), total: 100)
                        .tint(AppTheme.brand)
                    Text("\(entry.readingProgress)% lu")
                        .font(.caption2)
                        .foregroundStyle(AppTheme.textTertiary)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .dashboardCard()
    }

    // MARK: Recently read

    private func recentlyReadSection(_ entries: [ReadingEntry]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Lu récemment")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(AppTheme.textPrimary)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 12) {
                    ForEach(entries) { entry in
                        VStack(alignment: .leading, spacing: 6) {
                            AsyncImage(url: entry.thumbnail.secureImageURL) { phase in
                                if let image = phase.image {
                                    image.resizable().aspectRatio(contentMode: .fill)
                                } else {
                                    Image(systemName: "book.closed.fill").foregroundStyle(AppTheme.textTertiary)
                                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                                }
                            }
                            .frame(width: 84, height: 118)
                            .background(.black.opacity(0.3), in: .rect(cornerRadius: 10))
                            .clipShape(.rect(cornerRadius: 10))

                            Text(entry.title)
                                .font(.caption2.weight(.medium))
                                .foregroundStyle(AppTheme.textPrimary)
                                .lineLimit(1)
                                .frame(width: 84, alignment: .leading)
                        }
                    }
                }
            }
        }
    }

    // MARK: Stats section

    @ViewBuilder
    private var statsSection: some View {
        if let stats = viewModel?.stats {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Text("DEMANDES")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(AppTheme.textSecondary)
                    Spacer()
                    Text("\(stats.total) au total")
                        .font(.caption2)
                        .foregroundStyle(AppTheme.textTertiary)
                }

                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                    DashboardStatTile(title: "Complétées", value: "\(stats.completed)", systemImage: "checkmark.circle.fill", tint: AppTheme.statusGreen)
                    DashboardStatTile(title: "En attente", value: "\(stats.pending)", systemImage: "clock.fill", tint: AppTheme.statusOrange)
                    DashboardStatTile(title: "Annulées", value: "\(stats.canceled)", systemImage: "xmark.circle.fill", tint: AppTheme.statusRed)
                    DashboardStatTile(title: "Téléchargées", value: "\(stats.downloaded)", systemImage: "arrow.down.circle.fill", tint: AppTheme.brand)
                    DashboardStatTile(title: "Signalées", value: "\(stats.reported)", systemImage: "exclamationmark.triangle.fill", tint: AppTheme.statusOrange)
                    DashboardStatTile(title: "Taux de complétion", value: "\(stats.completionRate)%", systemImage: "chart.pie.fill", tint: AppTheme.statusBlue)
                }

                progressRow(title: "Taux de complétion", value: stats.completionRate, trailingLabel: "\(stats.completionRate)%", tint: AppTheme.statusGreen)
            }
        } else if viewModel?.isLoadingStats == true {
            ProgressView().tint(AppTheme.brand).frame(maxWidth: .infinity)
        }
    }

    private var achievementsLink: some View {
        NavigationLink {
            AchievementsView()
        } label: {
            HStack(spacing: 12) {
                Image(systemName: "trophy.fill")
                    .font(.body.weight(.medium))
                    .foregroundStyle(AppTheme.brand)
                    .frame(width: 24)
                Text("Succès")
                    .foregroundStyle(AppTheme.textPrimary)
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(AppTheme.textTertiary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .dashboardCard(cornerRadius: 18, padding: 16)
    }

    // MARK: Sync sections (Calibre-Web / Hardcover)

    private func syncSection(title: String, synced: Int, failed: Int, rate: Int?) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(title.uppercased())
                .font(.caption.weight(.semibold))
                .foregroundStyle(AppTheme.textSecondary)

            HStack(spacing: 10) {
                DashboardStatTile(title: "synchronisés", value: "\(synced)", systemImage: "checkmark.square.fill", tint: AppTheme.statusGreen)
                DashboardStatTile(title: failed == 1 ? "échoué" : "échoués", value: "\(failed)", systemImage: "xmark.square.fill", tint: AppTheme.statusRed)
                DashboardStatTile(title: "taux de sync", value: rate.map { "\($0)%" } ?? "–", systemImage: "chart.bar.fill", tint: AppTheme.statusBlue)
            }

            if let rate {
                progressRow(title: "Livres synchronisés", value: rate, trailingLabel: "\(synced) / \(synced + failed)", tint: AppTheme.brand)
            }
        }
    }

    private func progressRow(title: String, value: Int, trailingLabel: String, tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(title).foregroundStyle(AppTheme.textSecondary)
                Spacer()
                Text(trailingLabel).foregroundStyle(AppTheme.textPrimary)
            }
            .font(.subheadline)

            ProgressView(value: Double(value), total: 100)
                .tint(tint)
        }
        .dashboardCard(cornerRadius: 14, padding: 12)
    }

    // MARK: Account

    private func accountCard(_ user: User) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 16) {
                avatar(for: user)
                VStack(alignment: .leading, spacing: 4) {
                    Text(user.username)
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(AppTheme.textPrimary)
                    roleBadge(for: user)
                }
                Spacer()
            }

            Divider().overlay(AppTheme.cardBorder)

            infoRow("Email", (user.email?.isEmpty ?? true) ? "Non renseigné" : user.email!)
            if user.email?.isEmpty == false {
                infoRowStatus(
                    "Email vérifié",
                    text: user.emailVerified == true ? "Vérifié" : "Non vérifié",
                    tint: user.emailVerified == true ? AppTheme.statusGreen : AppTheme.statusOrange
                )
            }
            if let createdAt = user.createdAt {
                infoRow("Membre depuis", createdAt.formatted(date: .abbreviated, time: .omitted))
            }
            infoRowStatus(
                "Double authentification",
                text: user.twoFactor?.enabled == true ? "Activée" : "Désactivée",
                tint: user.twoFactor?.enabled == true ? AppTheme.statusGreen : AppTheme.textSecondary
            )
        }
        .dashboardCard()
    }

    // MARK: Admin (submenu, admins only)

    // MARK: Small building blocks

    private func avatar(for user: User) -> some View {
        Circle()
            .fill(AppTheme.brand.opacity(0.25))
            .frame(width: 56, height: 56)
            .overlay {
                if let data = user.avatarImageData, let uiImage = UIImage(data: data) {
                    Image(uiImage: uiImage)
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                        .frame(width: 56, height: 56)
                        .clipShape(Circle())
                } else {
                    Text(initials(for: user.username))
                        .font(.headline)
                        .foregroundStyle(AppTheme.brand)
                }
            }
    }

    private func roleBadge(for user: User) -> some View {
        Label(user.isAdmin ? "Administrateur" : "Utilisateur", systemImage: user.isAdmin ? "shield.lefthalf.filled" : "person.fill")
            .font(.caption.weight(.medium))
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .foregroundStyle(user.isAdmin ? AppTheme.statusOrange : AppTheme.textSecondary)
            .background((user.isAdmin ? AppTheme.statusOrange : AppTheme.textSecondary).opacity(0.15), in: .capsule)
    }

    private func initials(for username: String) -> String {
        String(username.prefix(2)).uppercased()
    }

    private func infoRow(_ title: String, _ value: String) -> some View {
        HStack {
            Text(title).foregroundStyle(AppTheme.textSecondary)
            Spacer()
            Text(value).foregroundStyle(AppTheme.textPrimary)
        }
        .font(.subheadline)
    }

    private func infoRowStatus(_ title: String, text: String, tint: Color) -> some View {
        HStack {
            Text(title).foregroundStyle(AppTheme.textSecondary)
            Spacer()
            HStack(spacing: 4) {
                Circle().fill(tint).frame(width: 6, height: 6)
                Text(text).foregroundStyle(tint)
            }
        }
        .font(.subheadline)
    }
}
