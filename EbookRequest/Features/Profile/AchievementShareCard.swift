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

    /// `nil` for boolean categories, and for progressive ones until the server returns an
    /// unlock-date field (not in the API yet — see the handoff note in project memory).
    var unlockedDate: Date? { nil }
}

/// Fixed-size card rendered off-screen (see `AchievementShareSheet`) and turned into an image to
/// share — deliberately NOT reusing the in-list medallion styling 1:1, since a shared image needs
/// its own branding (app name) that a list row doesn't.
struct AchievementShareCard: View {
    let item: AchievementShareItem

    private static let dateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "fr_FR")
        formatter.dateFormat = "d MMMM yyyy"
        return formatter
    }()

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [Color(hex: "0d0d1a"), Color(hex: "17172b"), item.accentColor.opacity(0.4)],
                startPoint: .top, endPoint: .bottom
            )

            RadialGradient(
                colors: [item.accentColor.opacity(0.35), .clear],
                center: .init(x: 0.5, y: 0.32), startRadius: 10, endRadius: 260
            )

            VStack(spacing: 0) {
                Spacer(minLength: 36)

                ZStack {
                    Circle()
                        .stroke(item.accentColor.opacity(0.25), lineWidth: 14)
                        .frame(width: 196, height: 196)
                    Circle()
                        .fill(item.accentColor.opacity(0.16))
                        .frame(width: 160, height: 160)
                    Circle()
                        .stroke(item.accentColor, lineWidth: 3)
                        .frame(width: 160, height: 160)
                    Image(systemName: AchievementDisplay.symbolName(for: item.category.id))
                        .font(.system(size: 62, weight: .semibold))
                        .foregroundStyle(item.accentColor)
                }
                .compositingGroup()
                .shadow(color: item.accentColor.opacity(0.55), radius: 28)

                VStack(spacing: 10) {
                    if let rankLabel = item.rankLabel {
                        Text(rankLabel.uppercased())
                            .font(.caption.weight(.bold))
                            .tracking(2.5)
                            .foregroundStyle(item.accentColor)
                            .padding(.top, 28)
                    }

                    Text(item.category.label)
                        .font(.title2.weight(.bold))
                        .foregroundStyle(.white)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 32)

                    HStack(spacing: 8) {
                        if let threshold = item.tier?.threshold {
                            statPill("Palier \(threshold)")
                        }
                        if let date = item.unlockedDate {
                            statPill(Self.dateFormatter.string(from: date))
                        }
                    }
                    .padding(.top, 2)
                }

                Spacer(minLength: 28)

                Divider().overlay(.white.opacity(0.12)).padding(.horizontal, 48)

                HStack(spacing: 8) {
                    Image(systemName: "trophy.fill")
                        .font(.caption)
                        .foregroundStyle(item.accentColor)
                    Text("EbookRequest")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.white.opacity(0.6))
                }
                .padding(.vertical, 20)
            }
        }
        .frame(width: 400, height: 520)
    }

    private func statPill(_ text: String) -> some View {
        Text(text)
            .font(.caption2.weight(.semibold))
            .foregroundStyle(.white.opacity(0.85))
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .background(.white.opacity(0.1), in: Capsule())
    }
}
