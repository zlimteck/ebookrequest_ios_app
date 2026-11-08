import SwiftUI
import Charts

struct AdminDashboardView: View {
    @Environment(SessionManager.self) private var session
    @State private var viewModel: AdminDashboardViewModel?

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
        .navigationTitle("Tableau de bord")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            if viewModel == nil {
                viewModel = AdminDashboardViewModel(client: session.apiClient)
            }
            guard let viewModel else { return }
            // Independent requests, run together — health checks have their own per-service
            // timeouts server-side (up to a few seconds each) so this genuinely benefits from
            // not waiting on `stats()` first.
            async let statsLoad: Void = viewModel.load()
            async let healthCheck: Void = viewModel.checkHealth()
            _ = await (statsLoad, healthCheck)
        }
    }

    @ViewBuilder
    private func content(_ viewModel: AdminDashboardViewModel) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                if let errorMessage = viewModel.errorMessage {
                    Label(errorMessage, systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(AppTheme.statusRed)
                }

                if let stats = viewModel.stats {
                    statsSection(stats)
                    topUsersSection(stats.topUsers)
                    weeklyChartSection(stats.requestsByWeek)
                    statusBreakdownSection(stats.requests)
                    autoDownloadsSection(stats.valentine)
                    aiSection(stats.aiRequests)
                    uploadsSection(stats.uploads)
                } else if viewModel.isLoading {
                    ProgressView().tint(AppTheme.brand).frame(maxWidth: .infinity)
                }

                healthSection(viewModel)
            }
            .padding(20)
        }
        .refreshable {
            async let statsLoad: Void = viewModel.load()
            async let healthCheck: Void = viewModel.checkHealth()
            _ = await (statsLoad, healthCheck)
        }
    }

    private func statsSection(_ stats: AdminStats) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Utilisateurs").font(.headline).foregroundStyle(AppTheme.textPrimary)
                Spacer()
                Text("\(stats.users.total) au total").font(.caption).foregroundStyle(AppTheme.textTertiary)
            }
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                DashboardStatTile(title: "Actifs (30j)", value: "\(stats.users.active)", systemImage: "checkmark.circle.fill", tint: AppTheme.statusGreen)
                DashboardStatTile(title: "Nouveaux (30j)", value: "\(stats.users.new)", systemImage: "person.badge.plus", tint: AppTheme.statusBlue)
                DashboardStatTile(title: "Avec demandes en attente", value: "\(stats.users.withPending)", systemImage: "clock", tint: AppTheme.statusOrange)
            }

            HStack {
                Text("Demandes").font(.headline).foregroundStyle(AppTheme.textPrimary)
                Spacer()
                Text("\(stats.requests.total) au total").font(.caption).foregroundStyle(AppTheme.textTertiary)
            }
            .padding(.top, 8)
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                DashboardStatTile(title: "En attente", value: "\(stats.requests.pending)", systemImage: "clock", tint: AppTheme.statusOrange)
                DashboardStatTile(title: "Complétées", value: "\(stats.requests.completed)", systemImage: "checkmark.circle.fill", tint: AppTheme.statusGreen)
                DashboardStatTile(title: "Annulées", value: "\(stats.requests.cancelled)", systemImage: "xmark.circle.fill", tint: AppTheme.statusRed)
                DashboardStatTile(title: "Signalements", value: "\(stats.requests.reported)", systemImage: "exclamationmark.triangle", tint: AppTheme.statusOrange)
            }

            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("Taux de complétion").foregroundStyle(AppTheme.textPrimary)
                    Spacer()
                    Text("\(stats.requests.completionRate)%").foregroundStyle(AppTheme.textSecondary)
                }
                .font(.subheadline)
                ProgressView(value: Double(stats.requests.completionRate), total: 100)
                    .tint(AppTheme.brand)
            }
            .dashboardCard(cornerRadius: 16, padding: 14)
        }
    }

    private func topUsersSection(_ topUsers: [AdminStats.TopUser]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Top utilisateurs").font(.headline).foregroundStyle(AppTheme.textPrimary)
            VStack(spacing: 0) {
                ForEach(topUsers) { user in
                    HStack {
                        Text(user.username).foregroundStyle(AppTheme.textPrimary)
                        Spacer()
                        Text("\(user.completed)/\(user.total) complétées")
                            .font(.caption)
                            .foregroundStyle(AppTheme.textSecondary)
                    }
                    .padding(.vertical, 8)
                    if user.id != topUsers.last?.id {
                        Divider().overlay(AppTheme.cardBorder)
                    }
                }
            }
            .dashboardCard(cornerRadius: 16, padding: 16)
        }
    }

    // MARK: Weekly chart

    private func weeklyChartSection(_ weeks: [AdminStats.WeeklyCount]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text("Demandes par semaine")
                    .font(.headline)
                    .foregroundStyle(AppTheme.textPrimary)
                Text("(12 dernières semaines)")
                    .font(.caption)
                    .foregroundStyle(AppTheme.textTertiary)
            }

            Chart(weeks) { week in
                AreaMark(x: .value("Semaine", week.label), y: .value("Demandes", week.count))
                    .foregroundStyle(
                        LinearGradient(
                            colors: [AppTheme.brand.opacity(0.35), AppTheme.brand.opacity(0)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .interpolationMethod(.catmullRom)
                LineMark(x: .value("Semaine", week.label), y: .value("Demandes", week.count))
                    .foregroundStyle(AppTheme.brand)
                    .lineStyle(StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
                    .interpolationMethod(.catmullRom)
                PointMark(x: .value("Semaine", week.label), y: .value("Demandes", week.count))
                    .foregroundStyle(AppTheme.brand)
                    .symbolSize(28)
            }
            .chartXAxis {
                AxisMarks(values: .automatic(desiredCount: 4)) {
                    AxisGridLine().foregroundStyle(.clear)
                    AxisTick().foregroundStyle(.clear)
                    AxisValueLabel().foregroundStyle(AppTheme.textTertiary).font(.caption2)
                }
            }
            .chartYAxis {
                AxisMarks { value in
                    AxisGridLine().foregroundStyle(AppTheme.cardBorder)
                    AxisTick().foregroundStyle(.clear)
                    AxisValueLabel().foregroundStyle(AppTheme.textTertiary).font(.caption2)
                }
            }
            .frame(height: 170)
            .padding(.top, 4)
            .dashboardCard(cornerRadius: 16, padding: 16)
        }
    }

    // MARK: Status breakdown

    private func statusBreakdownSection(_ requests: AdminStats.RequestStats) -> some View {
        let rows: [(label: String, value: Int, tint: Color)] = [
            ("En attente", requests.pending, AppTheme.statusOrange),
            ("Complétées", requests.completed, AppTheme.statusGreen),
            ("Signalées", requests.reported, AppTheme.statusOrange),
            ("Annulées", requests.cancelled, AppTheme.statusRed),
        ]
        return VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text("Répartition des demandes")
                    .font(.headline)
                    .foregroundStyle(AppTheme.textPrimary)
                Text("par statut")
                    .font(.caption)
                    .foregroundStyle(AppTheme.textTertiary)
            }

            // Hand-built rows rather than a Swift Charts category axis — `AxisValueLabel` has no
            // reliable way to guarantee a fixed-width leading label column here, and with four
            // French labels of very different lengths ("En attente" vs "Complétées") it either
            // truncated ("En atte…") or wrapped to a second line, which threw off the vertical
            // alignment between a row's label, its bar, and its value (reported directly: the
            // labels looked "mal placées" relative to their bars). A fixed-width `Text` column
            // guarantees every label/bar/value triplet lines up regardless of text length.
            let maxValue = max(1, rows.map(\.value).max() ?? 0)
            VStack(spacing: 10) {
                ForEach(rows, id: \.label) { row in
                    HStack(spacing: 10) {
                        Text(row.label)
                            .font(.caption)
                            .foregroundStyle(AppTheme.textSecondary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)
                            .frame(width: 78, alignment: .leading)

                        GeometryReader { geometry in
                            let barWidth = max(6, geometry.size.width * CGFloat(row.value) / CGFloat(maxValue))
                            // The trailing corners only round when the bar reaches the track's
                            // own right edge (value == max) — otherwise the trailing edge sits
                            // inside the track, not at a real end, and rounding it too made the
                            // two corners overlap into a misshapen blob for small values (ex.
                            // 2/100) — confirmed via screenshot. A full bar needs it rounded to
                            // match the track's rounded right end, or it looks flat-clipped.
                            let isFull = barWidth >= geometry.size.width - 0.5
                            ZStack(alignment: .leading) {
                                RoundedRectangle(cornerRadius: 6, style: .continuous)
                                    .fill(AppTheme.cardBorder)
                                UnevenRoundedRectangle(
                                    topLeadingRadius: 6, bottomLeadingRadius: 6,
                                    bottomTrailingRadius: isFull ? 6 : 0, topTrailingRadius: isFull ? 6 : 0,
                                    style: .continuous
                                )
                                .fill(row.tint.gradient)
                                .frame(width: barWidth)
                            }
                        }
                        .frame(height: 18)

                        Text("\(row.value)")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(AppTheme.textSecondary)
                            .frame(width: 26, alignment: .trailing)
                    }
                }
            }
            .padding(.top, 4)
            .dashboardCard(cornerRadius: 16, padding: 16)
        }
    }

    // MARK: Auto downloads (Valentine)

    private func autoDownloadsSection(_ valentine: AdminStats.AutoDownloadStats) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("Téléchargements automatiques", systemImage: "heart")
                .font(.headline)
                .foregroundStyle(AppTheme.textPrimary)
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                DashboardStatTile(title: "cette semaine", value: "\(valentine.thisWeek)", systemImage: "calendar", tint: AppTheme.brand)
                DashboardStatTile(title: "au total", value: "\(valentine.total)", systemImage: "arrow.down.circle.fill", tint: AppTheme.statusBlue)
                DashboardStatTile(title: "des complétées", value: "\(valentine.successRate)%", systemImage: "percent", tint: AppTheme.statusGreen)
                DashboardStatTile(title: "en attente +7j", value: "\(valentine.stuck)", systemImage: "exclamationmark.circle", tint: AppTheme.statusOrange)
            }
        }
    }

    // MARK: AI

    private func aiSection(_ ai: AdminStats.AIStats) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label("IA", systemImage: "cpu")
                    .font(.headline)
                    .foregroundStyle(AppTheme.textPrimary)
                Spacer()
                Text("\(ai.total) requêtes").font(.caption).foregroundStyle(AppTheme.textTertiary)
            }
            if let provider = ai.currentProvider {
                Text("Provider : \(provider)\(ai.currentModel.map { " · modèle : \($0)" } ?? "")")
                    .font(.caption)
                    .foregroundStyle(AppTheme.textSecondary)
            }
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                DashboardStatTile(title: "taux de succès", value: "\(ai.successRate)%", systemImage: "checkmark.seal.fill", tint: AppTheme.statusGreen)
                DashboardStatTile(title: "réussies", value: "\(ai.successful)", systemImage: "checkmark.circle.fill", tint: AppTheme.statusBlue)
                DashboardStatTile(title: "échouées", value: "\(ai.failed)", systemImage: "xmark.circle.fill", tint: AppTheme.statusRed)
                DashboardStatTile(title: "temps moyen", value: formattedResponseTime(ai.avgResponseTime), systemImage: "timer", tint: AppTheme.brand)
            }
        }
    }

    private func formattedResponseTime(_ milliseconds: Int) -> String {
        String(format: "%.1fs", Double(milliseconds) / 1000)
    }

    // MARK: Storage

    private func uploadsSection(_ uploads: AdminStats.UploadsStats) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("Stockage des ebooks", systemImage: "externaldrive")
                .font(.headline)
                .foregroundStyle(AppTheme.textPrimary)
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                DashboardStatTile(title: "utilisés", value: formattedBytes(uploads.totalSize), systemImage: "internaldrive", tint: AppTheme.brand)
                DashboardStatTile(title: "fichiers", value: "\(uploads.fileCount)", systemImage: "doc.fill", tint: AppTheme.statusBlue)
            }
        }
    }

    private func formattedBytes(_ bytes: Int) -> String {
        ByteCountFormatter.string(fromByteCount: Int64(bytes), countStyle: .file)
    }

    private func healthSection(_ viewModel: AdminDashboardViewModel) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Santé des services").font(.headline).foregroundStyle(AppTheme.textPrimary)
                Spacer()
                Button {
                    Task { await viewModel.checkHealth() }
                } label: {
                    if viewModel.isCheckingHealth {
                        ProgressView().tint(.white)
                    } else {
                        Label("Vérifier", systemImage: "arrow.clockwise")
                    }
                }
                .tint(AppTheme.brand)
                .disabled(viewModel.isCheckingHealth)
            }

            Group {
                if let health = viewModel.health {
                    VStack(spacing: 0) {
                        ForEach(Array(health.entries.enumerated()), id: \.offset) { index, entry in
                            VStack(alignment: .leading, spacing: 2) {
                                HStack {
                                    Text(entry.name).foregroundStyle(AppTheme.textPrimary)
                                    Spacer()
                                    healthBadge(entry.status)
                                }
                                if let count = entry.status?.count, entry.status?.isHealthy == true {
                                    Text("\(count) annonce\(count > 1 ? "s" : "") à venir")
                                        .font(.caption2)
                                        .foregroundStyle(AppTheme.textTertiary)
                                }
                            }
                            .padding(.vertical, 8)
                            if index != health.entries.count - 1 {
                                Divider().overlay(AppTheme.cardBorder)
                            }
                        }
                    }
                } else if viewModel.isCheckingHealth {
                    ProgressView().tint(AppTheme.brand).frame(maxWidth: .infinity)
                } else {
                    Text("Impossible de vérifier les services pour l'instant.")
                        .font(.caption)
                        .foregroundStyle(AppTheme.textSecondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .dashboardCard(cornerRadius: 16, padding: 16)
        }
    }

    @ViewBuilder
    private func healthBadge(_ status: ServiceStatus?) -> some View {
        if let status, !status.isEnabled {
            Label("Désactivé", systemImage: "minus.circle").font(.caption).foregroundStyle(AppTheme.textTertiary)
        } else if status?.isHealthy == true {
            Label("OK", systemImage: "checkmark.circle.fill").font(.caption).foregroundStyle(AppTheme.statusGreen)
        } else {
            Label("Indisponible", systemImage: "xmark.circle.fill").font(.caption).foregroundStyle(AppTheme.statusRed)
        }
    }
}
