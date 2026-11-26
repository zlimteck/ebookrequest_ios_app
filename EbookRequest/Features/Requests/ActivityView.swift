import SwiftUI
import Charts

/// Same hex values as the web app's `ActivityPage.jsx` (`ORIGIN_COLORS`/`CATEGORY_COLORS`) — kept
/// as exact literals here rather than reusing `AppTheme.brand`/`.statusGreen`, since those are
/// per-account theme colors that can differ from person to person, while these badges/chart are
/// meant to read identically to the web version regardless of the app's own accent color.
private enum ActivityColors {
    static let originAuto = Color(hex: "10b981")
    static let originManual = Color(hex: "6366f1")
    static let categoryEbook = Color(hex: "818cf8")
    static let categoryComic = Color(hex: "f59e0b")
    static let categoryManga = Color(hex: "ff4f4f")

    static func forCategory(_ category: RequestCategory) -> Color {
        switch category {
        case .ebook: return categoryEbook
        case .comic: return categoryComic
        case .manga: return categoryManga
        case .unspecified: return categoryEbook
        }
    }

    /// Shorter than `RequestCategory.displayName` ("Livre numérique") on purpose — matches the
    /// web app's own `CATEGORY_LABELS` exactly (`{ ebook: 'Ebook', comic: 'BD', manga: 'Manga' }`),
    /// which fits a small badge/stat tile far better than the longer label used elsewhere in the
    /// app (category picker, request detail). Local to this screen, not a change to the shared
    /// enum — that label is correct in its other, more spacious contexts.
    static func label(for category: RequestCategory) -> String {
        switch category {
        case .ebook: return "Ebook"
        case .comic: return "BD"
        case .manga: return "Manga"
        case .unspecified: return "Toutes"
        }
    }
}

/// Instance-wide activity feed (issue #40 server-side) — recently completed requests across
/// every user, anonymized (no username anywhere), with aggregate stats. Mirrors the web app's
/// `ActivityPage.jsx` section-for-section: stat row, category filter, card grid, pagination,
/// 30-day trend chart, auto-vs-manual and by-category breakdowns.
struct ActivityView: View {
    @Environment(SessionManager.self) private var session
    @State private var viewModel: ActivityViewModel?

    // `alignment: .top` is required here: a `GridItem`'s default is `.center`, so when one
    // card's title wraps to 2 lines its cell gets taller than its row neighbors, and those
    // shorter cells — covers included — get vertically re-centered in the row instead of
    // staying flush at the top, visibly misaligning the covers between columns. The minimum
    // matches `activityCard`'s own fixed cover width so each column is sized close to its
    // content, not stretched well past it.
    private let columns = [GridItem(.adaptive(minimum: 110), spacing: 12, alignment: .top)]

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
        .navigationTitle("Activité")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            if viewModel == nil {
                viewModel = ActivityViewModel(client: session.apiClient)
            }
            await viewModel?.reload()
            // Best-effort — a 404 from a server not yet updated with this achievement (added
            // 2026-09-30, not deployed to prod as of this change) shouldn't surface an error on
            // a screen that otherwise works fine.
            try? await UserService(client: session.apiClient).reportActivityVisited()
        }
    }

    @ViewBuilder
    private func content(_ viewModel: ActivityViewModel) -> some View {
        if !viewModel.isEnabled {
            ContentUnavailableView(
                "Flux désactivé",
                systemImage: "eye.slash",
                description: Text("Ce flux d'activité a été désactivé par un administrateur.")
            )
        } else {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    if let errorMessage = viewModel.errorMessage {
                        Text(errorMessage).font(.footnote).foregroundStyle(AppTheme.statusRed)
                    }

                    if let stats = viewModel.stats {
                        statsCard(stats)
                    }

                    categoryFilterMenu(viewModel)

                    if viewModel.items.isEmpty && !viewModel.isLoading {
                        ContentUnavailableView(
                            "Aucune activité",
                            systemImage: "clock.arrow.circlepath",
                            description: Text("Aucune demande complétée pour le moment.")
                        )
                        .frame(maxWidth: .infinity)
                        .padding(.top, 40)
                    } else {
                        LazyVGrid(columns: columns, spacing: 12) {
                            ForEach(viewModel.items) { item in
                                activityCard(item)
                                    .onAppear {
                                        Task { await viewModel.loadMoreIfNeeded(currentItem: item) }
                                    }
                            }
                        }
                        if viewModel.isLoadingMore {
                            ProgressView().tint(AppTheme.brand).frame(maxWidth: .infinity).padding(.top, 8)
                        }
                    }

                    if let stats = viewModel.stats, !stats.dailyTrend.isEmpty {
                        trendChartCard(stats.dailyTrend)
                    }

                    if let stats = viewModel.stats, !stats.originBreakdown.isEmpty {
                        breakdownCard(
                            title: "Automatique vs manuel",
                            entries: stats.originBreakdown.map {
                                (label: $0.origin.displayName, count: $0.count, color: $0.origin == .auto ? ActivityColors.originAuto : ActivityColors.originManual)
                            }
                        )
                    }

                    if let stats = viewModel.stats, !stats.categoryBreakdown.isEmpty {
                        breakdownCard(
                            title: "Répartition par catégorie",
                            entries: stats.categoryBreakdown.map { (label: ActivityColors.label(for: $0.category), count: $0.count, color: ActivityColors.forCategory($0.category)) }
                        )
                    }
                }
                .padding(20)
            }
        }
    }

    // MARK: Stats

    private func statsCard(_ stats: ActivityStats) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionTitle("Statistiques", systemImage: "chart.bar")

            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 14) {
                statItem(value: "\(stats.totalCompleted)", label: "Au total")
                statItem(value: "\(stats.completedThisMonth)", label: "Ce mois-ci")
                statItem(value: stats.topCategory.map(ActivityColors.label(for:)) ?? "Aucune", label: "Catégorie la plus demandée")
                if let bestMonth = stats.bestMonth {
                    statItem(value: "\(bestMonth.count)", label: "Meilleur mois (\(bestMonth.displayName))")
                }
            }
        }
        .dashboardCard()
    }

    private func statItem(value: String, label: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value)
                .font(.title3.weight(.bold))
                .foregroundStyle(AppTheme.brand)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text(label)
                .font(.caption2)
                .foregroundStyle(AppTheme.textSecondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: Category filter

    private func categoryFilterMenu(_ viewModel: ActivityViewModel) -> some View {
        @Bindable var viewModel = viewModel
        return Menu {
            Picker("Catégorie", selection: $viewModel.categoryFilter) {
                Text("Toutes").tag(RequestCategory?.none)
                ForEach(RequestCategory.allCases.filter { $0 != .unspecified }) { category in
                    Text(ActivityColors.label(for: category)).tag(RequestCategory?.some(category))
                }
            }
        } label: {
            Label(
                viewModel.categoryFilter.map(ActivityColors.label(for:)) ?? "Toutes les catégories",
                systemImage: "line.3.horizontal.decrease.circle"
            )
            .font(.subheadline.weight(.medium))
        }
        .tint(AppTheme.brand)
        .onChange(of: viewModel.categoryFilter) { _, _ in
            Task { await viewModel.reload() }
        }
    }

    // MARK: Card grid

    /// Fixed 2:3 cover box (not derived from the grid column's own width): with `.adaptive`
    /// columns, a lone item in the last row or a slightly uneven division of the row width can
    /// still give every column the *same* computed width in principle, but a size tied to that
    /// computed width is one more thing that can drift between cards. A hardcoded box is
    /// trivially identical for every card, which is what was actually asked for — "all the same
    /// size, no different sizes" — rather than "same size most of the time, computed per column".
    private static let coverWidth: CGFloat = 110
    private static let coverHeight: CGFloat = coverWidth * 3 / 2

    private func activityCard(_ item: ActivityItem) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            ZStack(alignment: .topTrailing) {
                AsyncImage(url: item.thumbnail.secureImageURL) { phase in
                    if let image = phase.image {
                        image.resizable().aspectRatio(contentMode: .fill)
                            .frame(width: Self.coverWidth, height: Self.coverHeight)
                            .clipped()
                    } else {
                        Image(systemName: "book.closed.fill").foregroundStyle(AppTheme.textTertiary)
                            .frame(width: Self.coverWidth, height: Self.coverHeight)
                    }
                }
                .background(AppTheme.imagePlaceholderFill, in: .rect(cornerRadius: 10))
                .clipShape(.rect(cornerRadius: 10))

                // Category badge above origin badge — the web version shows both stacked in the
                // top-right corner of the cover (plus a format badge this iOS card leaves out,
                // already visible as plain text lower down via `item.format` if present).
                VStack(alignment: .trailing, spacing: 4) {
                    badge(ActivityColors.label(for: item.category), color: ActivityColors.forCategory(item.category))
                    originBadge(item.origin)
                }
                .padding(6)
            }

            Text(item.title)
                .font(.caption.weight(.medium))
                .foregroundStyle(AppTheme.textPrimary)
                .lineLimit(2)
                .frame(width: Self.coverWidth, alignment: .leading)
            Text("\(item.author) · \(item.completedAt.formatted(date: .abbreviated, time: .omitted))")
                .font(.caption2)
                .foregroundStyle(AppTheme.textSecondary)
                .lineLimit(1)
                .frame(width: Self.coverWidth, alignment: .leading)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func originBadge(_ origin: ActivityOrigin) -> some View {
        badge(origin == .auto ? "Auto" : "Manuel", color: origin == .auto ? ActivityColors.originAuto : ActivityColors.originManual)
    }

    private func badge(_ text: String, color: Color) -> some View {
        Text(text)
            .font(.caption2.weight(.semibold))
            .foregroundStyle(.white)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(color, in: .capsule)
    }

    // MARK: Charts

    private func trendChartCard(_ trend: [ActivityDailyTrendPoint]) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionTitle("Tendance sur 30 jours", systemImage: "chart.line.uptrend.xyaxis")

            Chart(trend, id: \.date) { point in
                if let date = point.parsedDate {
                    // Same indigo (#6366f1) as the web chart's `borderColor`/`backgroundColor`,
                    // not `AppTheme.brand` — this line is meant to look the same across accounts
                    // regardless of their chosen accent color, matching the badge colors above.
                    AreaMark(x: .value("Date", date), y: .value("Demandes", point.count))
                        .foregroundStyle(ActivityColors.originManual.opacity(0.15))
                        .interpolationMethod(.catmullRom)
                    LineMark(x: .value("Date", date), y: .value("Demandes", point.count))
                        .foregroundStyle(ActivityColors.originManual)
                        .interpolationMethod(.catmullRom)
                }
            }
            .chartXAxis {
                AxisMarks(values: .stride(by: .day, count: 5)) { _ in
                    AxisValueLabel(format: .dateTime.day().month(), centered: true)
                        .font(.caption2)
                        .foregroundStyle(AppTheme.textTertiary)
                }
            }
            .chartYAxis {
                AxisMarks { _ in
                    AxisGridLine().foregroundStyle(AppTheme.cardBorder)
                    AxisValueLabel().font(.caption2).foregroundStyle(AppTheme.textTertiary)
                }
            }
            .frame(height: 160)
        }
        .dashboardCard()
    }

    private func breakdownCard(title: String, entries: [(label: String, count: Int, color: Color)]) -> some View {
        let maxCount = entries.map(\.count).max() ?? 0
        return VStack(alignment: .leading, spacing: 12) {
            sectionTitle(title, systemImage: "chart.bar.fill")

            VStack(alignment: .leading, spacing: 10) {
                ForEach(Array(entries.enumerated()), id: \.offset) { _, entry in
                    HStack(spacing: 10) {
                        Text(entry.label)
                            .font(.caption)
                            .foregroundStyle(AppTheme.textSecondary)
                            .frame(width: 100, alignment: .leading)
                        GeometryReader { geometry in
                            Capsule()
                                .fill(entry.color)
                                .frame(width: maxCount > 0 ? geometry.size.width * CGFloat(entry.count) / CGFloat(maxCount) : 0)
                        }
                        .frame(height: 8)
                        Text("\(entry.count)")
                            .font(.caption.weight(.medium))
                            .foregroundStyle(AppTheme.textPrimary)
                            .frame(width: 30, alignment: .trailing)
                    }
                }
            }
        }
        .dashboardCard()
    }

    private func sectionTitle(_ title: String, systemImage: String) -> some View {
        HStack(spacing: 6) {
            Image(systemName: systemImage).foregroundStyle(AppTheme.brand)
            Text(title).foregroundStyle(AppTheme.textPrimary)
        }
        .font(.subheadline.weight(.semibold))
    }
}
