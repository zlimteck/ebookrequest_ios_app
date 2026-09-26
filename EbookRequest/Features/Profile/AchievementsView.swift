import SwiftUI

struct AchievementsView: View {
    @Environment(SessionManager.self) private var session
    @State private var viewModel: AchievementsViewModel?
    @State private var shareItem: AchievementShareItem?

    var body: some View {
        ZStack {
            DashboardBackground()

            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    if let viewModel {
                        if let summary = viewModel.summary {
                            summaryCard(summary)
                        }
                        if let error = viewModel.errorMessage {
                            Text(error).font(.footnote).foregroundStyle(AppTheme.statusRed)
                        }
                        if viewModel.isLoading && viewModel.categories.isEmpty {
                            ProgressView().tint(AppTheme.brand).frame(maxWidth: .infinity).padding(.top, 40)
                        } else {
                            ForEach(viewModel.categories) { category in
                                categoryCard(category)
                            }
                        }
                    } else {
                        ProgressView().tint(AppTheme.brand).frame(maxWidth: .infinity).padding(.top, 40)
                    }
                }
                .padding(20)
            }
        }
        .navigationTitle("Succès")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            if viewModel == nil {
                viewModel = AchievementsViewModel(client: session.apiClient)
            }
            await viewModel?.load()
        }
        .refreshable { await viewModel?.load() }
        .sheet(item: $shareItem) { item in
            NavigationStack {
                AchievementShareSheet(item: item)
            }
        }
    }

    private func summaryCard(_ summary: AchievementsSummary) -> some View {
        HStack(spacing: 14) {
            ZStack {
                Circle()
                    .stroke(AppTheme.cardBorder, lineWidth: 6)
                Circle()
                    .trim(from: 0, to: summary.total > 0 ? CGFloat(summary.unlocked) / CGFloat(summary.total) : 0)
                    .stroke(AchievementDisplay.genericAccent, style: StrokeStyle(lineWidth: 6, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                Text("\(summary.unlocked)")
                    .font(.title3.weight(.bold))
                    .foregroundStyle(AppTheme.textPrimary)
            }
            .frame(width: 56, height: 56)

            VStack(alignment: .leading, spacing: 2) {
                Text("Succès débloqués").font(.subheadline.weight(.semibold)).foregroundStyle(AppTheme.textPrimary)
                Text("\(summary.unlocked) sur \(summary.total)").font(.caption).foregroundStyle(AppTheme.textSecondary)
            }
            Spacer()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .dashboardCard()
    }

    @ViewBuilder
    private func categoryCard(_ category: AchievementCategory) -> some View {
        if category.isSimpleBoolean {
            booleanCard(category)
        } else {
            progressiveCard(category)
        }
    }

    private func booleanCard(_ category: AchievementCategory) -> some View {
        Button {
            guard category.isUnlockedBoolean else { return }
            shareItem = AchievementShareItem(category: category, tier: nil)
        } label: {
            HStack(spacing: 14) {
                medallion(
                    systemImage: AchievementDisplay.symbolName(for: category.id),
                    color: category.isUnlockedBoolean ? AchievementDisplay.genericAccent : nil
                )
                VStack(alignment: .leading, spacing: 2) {
                    Text(category.label)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(category.isUnlockedBoolean ? AppTheme.textPrimary : AppTheme.textTertiary)
                    Text(category.isUnlockedBoolean ? "Débloqué" : "Verrouillé")
                        .font(.caption)
                        .foregroundStyle(AppTheme.textTertiary)
                }
                Spacer()
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!category.isUnlockedBoolean)
        .dashboardCard()
    }

    private func progressiveCard(_ category: AchievementCategory) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(category.label).font(.subheadline.weight(.semibold)).foregroundStyle(AppTheme.textPrimary)
                Spacer()
                if let count = category.count {
                    Text(formattedCount(count, for: category.id))
                        .font(.caption)
                        .foregroundStyle(AppTheme.textSecondary)
                }
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 14) {
                    ForEach(category.tiers ?? []) { tier in
                        Button {
                            guard tier.unlocked else { return }
                            shareItem = AchievementShareItem(category: category, tier: tier)
                        } label: {
                            VStack(spacing: 6) {
                                medallion(
                                    systemImage: AchievementDisplay.symbolName(for: category.id),
                                    color: tier.unlocked ? AchievementDisplay.color(for: tier.tier) : nil,
                                    size: 44
                                )
                                Text(tierLabel(tier.tier))
                                    .font(.caption2.weight(.medium))
                                    .foregroundStyle(tier.unlocked ? AppTheme.textSecondary : AppTheme.textTertiary)
                                Text(thresholdLabel(tier.threshold, for: category.id))
                                    .font(.caption2)
                                    .foregroundStyle(AppTheme.textTertiary)
                            }
                        }
                        .buttonStyle(.plain)
                        .disabled(!tier.unlocked)
                    }
                }
                .padding(.vertical, 2)
                .padding(.horizontal, 6)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .dashboardCard()
    }

    /// A locked medallion is always the same flat gray + lock glyph, regardless of category —
    /// the color argument is only ever set for an unlocked one, so `nil` reads as "draw it locked".
    private func medallion(systemImage: String, color: Color?, size: CGFloat = 52) -> some View {
        ZStack {
            Circle()
                .fill(color?.opacity(0.18) ?? AppTheme.cardBorder.opacity(0.4))
            Circle()
                .stroke(color ?? .clear, lineWidth: 2)
            Image(systemName: color != nil ? systemImage : "lock.fill")
                .font(.system(size: size * 0.4, weight: .semibold))
                .foregroundStyle(color ?? AppTheme.textTertiary)
        }
        .frame(width: size, height: size)
        // `.compositingGroup()` flattens the three layers into one shape before the shadow is
        // computed — without it, SwiftUI draws a separate soft-edged shadow behind each layer's
        // own bounding rect, which visibly reads as a square glow instead of following the circle.
        .compositingGroup()
        .shadow(color: (color ?? .clear).opacity(0.5), radius: color != nil ? 6 : 0)
    }

    private func tierLabel(_ tier: AchievementCategory.Tier) -> String {
        AchievementDisplay.label(for: tier)
    }

    private func formattedCount(_ count: Int, for categoryId: String) -> String {
        guard categoryId == "tenure" else { return "\(count)" }
        return count < 12 ? "\(count) mois" : "\(count / 12) an\(count / 12 > 1 ? "s" : "")"
    }

    private func thresholdLabel(_ threshold: Int, for categoryId: String) -> String {
        guard categoryId == "tenure" else { return "\(threshold)" }
        return threshold < 12 ? "\(threshold) mois" : "\(threshold / 12) an\(threshold / 12 > 1 ? "s" : "")"
    }
}

#Preview {
    NavigationStack {
        AchievementsView()
    }
}
