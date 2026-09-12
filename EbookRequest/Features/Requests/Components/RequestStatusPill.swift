import SwiftUI

/// Solid colored status pill for the dashboard-style request rows — matches the
/// reference design's "Missing"/"Complete"/"Upcoming" tags, unlike the more subtle
/// tinted-text `RequestStatusBadge` used in the still-native-styled screens.
struct RequestStatusPill: View {
    let status: RequestStatus

    var body: some View {
        HStack(spacing: 3) {
            Image(systemName: status.symbolName)
            Text(status.displayName)
        }
        .font(.caption2.weight(.semibold))
        .padding(.horizontal, 9)
        .padding(.vertical, 3)
        .foregroundStyle(.white)
        .background(Capsule().fill(color))
    }

    private var color: Color {
        switch status {
        case .pending: return AppTheme.statusOrange
        case .completed: return AppTheme.statusGreen
        case .canceled: return AppTheme.textTertiary
        case .reported: return AppTheme.statusRed
        }
    }
}
