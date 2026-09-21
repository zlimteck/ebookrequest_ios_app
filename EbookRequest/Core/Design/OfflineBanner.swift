import SwiftUI

/// Discreet banner shown when a screen is displaying `OfflineCache`d data rather than a fresh
/// load — never blocks the content underneath, just labels it as possibly stale.
struct OfflineBanner: View {
    let updatedAt: Date

    private static let timeFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.timeStyle = .short
        formatter.dateStyle = .none
        return formatter
    }()

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: "wifi.slash")
                .foregroundStyle(AppTheme.textTertiary)
            Text("Hors ligne · mis à jour à \(Self.timeFormatter.string(from: updatedAt))")
                .foregroundStyle(AppTheme.textSecondary)
        }
        .font(.caption)
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(AppTheme.pillFill, in: .capsule)
        .overlay(Capsule().stroke(AppTheme.cardBorder, lineWidth: 1))
    }
}
