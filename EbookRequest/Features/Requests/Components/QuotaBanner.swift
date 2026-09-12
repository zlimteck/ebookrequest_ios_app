import SwiftUI

struct QuotaBanner: View {
    let quota: RequestQuota

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                HStack(spacing: 6) {
                    Image(systemName: "gauge.with.dots.needle.50percent")
                        .foregroundStyle(AppTheme.brand)
                    Text("Quota de demandes")
                        .foregroundStyle(AppTheme.textPrimary)
                }
                .font(.subheadline.weight(.medium))
                Spacer()
                Text(quota.unlimited ? "Illimité" : "\(quota.used) / \(quota.limit)")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(AppTheme.textSecondary)
            }
            if !quota.unlimited {
                ProgressView(value: quota.progress)
                    .tint(quota.progress >= 1 ? AppTheme.statusRed : AppTheme.brand)
                Text("Fenêtre glissante de \(quota.days) jours")
                    .font(.caption)
                    .foregroundStyle(AppTheme.textTertiary)
            }
        }
        .dashboardCard(cornerRadius: 20)
    }
}
