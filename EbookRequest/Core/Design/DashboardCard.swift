import SwiftUI

/// Flat tinted card used throughout the dashboard-style screens — `AppTheme.cardFill` with a
/// subtle hairline border, no material blur. Matches the look of `.listRowBackground(AppTheme
/// .cardFill)` in the `Form`-based admin screens (Connecteurs & réglages) — a blurred
/// `.ultraThinMaterial` layer was tried here previously, but materials neutralize/desaturate
/// what's behind them to stay legible, which read as a duller, greyer card than the plain tint.
struct DashboardCardStyle: ViewModifier {
    var cornerRadius: CGFloat = 24
    var padding: CGFloat = 16

    func body(content: Content) -> some View {
        content
            .padding(padding)
            .background(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(AppTheme.cardFill)
            )
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .stroke(AppTheme.cardBorder, lineWidth: 1)
            )
    }
}

extension View {
    func dashboardCard(cornerRadius: CGFloat = 24, padding: CGFloat = 16) -> some View {
        modifier(DashboardCardStyle(cornerRadius: cornerRadius, padding: padding))
    }
}

/// Small rounded pill — used for the header title and small status tags.
struct DashboardPill<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        content
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(Capsule().fill(AppTheme.pillFill))
            .overlay(Capsule().stroke(AppTheme.cardBorder, lineWidth: 1))
    }
}

/// A single stat tile (value + label + icon) for the dashboard stat row.
struct DashboardStatTile: View {
    let title: String
    let value: String
    let systemImage: String
    var tint: Color = AppTheme.brand

    var body: some View {
        VStack(spacing: 6) {
            Image(systemName: systemImage)
                .font(.subheadline)
                .foregroundStyle(tint)
            Text(value)
                .font(.title3.weight(.semibold))
                .foregroundStyle(AppTheme.textPrimary)
            Text(title)
                .font(.caption2)
                .foregroundStyle(AppTheme.textTertiary)
                .multilineTextAlignment(.center)
                .lineLimit(2)
                // Reserves space for 2 lines always, so a tile with a short one-line title
                // (e.g. "Annulées") isn't shorter than a sibling in the same grid row whose
                // title wraps (e.g. "Taux de complétion") — keeps every tile the same height.
                // Centered (not top-aligned) so a one-line title still sits visually balanced
                // within that reserved space instead of hugging its top edge.
                .frame(height: 28, alignment: .center)
        }
        .frame(maxWidth: .infinity, alignment: .center)
        .dashboardCard(cornerRadius: 18, padding: 14)
    }
}
