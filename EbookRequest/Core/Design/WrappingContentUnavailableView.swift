import SwiftUI

/// `ContentUnavailableView`'s own title `Text` truncates to one line with no API to change that
/// — fine for a short fixed string, but a title built from user-typed search text ("Aucune
/// demande pour « Tintin au tibet »") can easily overflow and get clipped to "« Ti…" (reported by
/// the user as unreadable). This mirrors `ContentUnavailableView`'s look (icon, bold title,
/// secondary description) but lets the title wrap onto a second line instead of truncating.
struct WrappingContentUnavailableView: View {
    let title: String
    let systemImage: String
    let description: String

    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: systemImage)
                .font(.system(size: 36))
                .foregroundStyle(AppTheme.textTertiary)
            Text(title)
                .font(.title3.weight(.semibold))
                .foregroundStyle(AppTheme.textPrimary)
                .multilineTextAlignment(.center)
            Text(description)
                .font(.subheadline)
                .foregroundStyle(AppTheme.textSecondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 24)
    }
}
