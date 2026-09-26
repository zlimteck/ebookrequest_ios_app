import SwiftUI

/// What's being shared — a boolean category (`tier == nil`) or one specific unlocked tier of a
/// progressive category. Only ever constructed for something already unlocked (see
/// `AchievementsView`'s tap targets), so the card itself never has to render a locked state.
struct AchievementShareItem: Identifiable {
    let category: AchievementCategory
    let tier: AchievementCategory.TierProgress?
    var id: String { category.id + (tier?.id ?? "") }

    var accentColor: Color {
        tier.map { AchievementDisplay.color(for: $0.tier) } ?? AchievementDisplay.genericAccent
    }

    var rankLabel: String? {
        tier.map { AchievementDisplay.label(for: $0.tier) }
    }
}

/// Fixed-size card rendered off-screen (see `AchievementShareSheet`) and turned into an image to
/// share — deliberately NOT reusing the in-list medallion styling 1:1, since a shared image needs
/// its own branding (app name) that a list row doesn't.
struct AchievementShareCard: View {
    let item: AchievementShareItem

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [Color(hex: "17172b"), item.accentColor.opacity(0.35)],
                startPoint: .topLeading, endPoint: .bottomTrailing
            )

            VStack(spacing: 24) {
                Spacer()

                ZStack {
                    Circle()
                        .fill(item.accentColor.opacity(0.2))
                    Circle()
                        .stroke(item.accentColor, lineWidth: 4)
                    Image(systemName: AchievementDisplay.symbolName(for: item.category.id))
                        .font(.system(size: 64, weight: .semibold))
                        .foregroundStyle(item.accentColor)
                }
                .frame(width: 160, height: 160)
                .compositingGroup()
                .shadow(color: item.accentColor.opacity(0.6), radius: 24)

                VStack(spacing: 8) {
                    if let rankLabel = item.rankLabel {
                        Text(rankLabel.uppercased())
                            .font(.caption.weight(.bold))
                            .tracking(2)
                            .foregroundStyle(item.accentColor)
                    }
                    Text(item.category.label)
                        .font(.title.weight(.bold))
                        .foregroundStyle(.white)
                        .multilineTextAlignment(.center)
                    Text("Succès débloqué")
                        .font(.subheadline)
                        .foregroundStyle(.white.opacity(0.7))
                }
                .padding(.horizontal, 32)

                Spacer()

                Text("EbookRequest")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.white.opacity(0.5))
                    .padding(.bottom, 28)
            }
        }
        .frame(width: 400, height: 500)
    }
}
