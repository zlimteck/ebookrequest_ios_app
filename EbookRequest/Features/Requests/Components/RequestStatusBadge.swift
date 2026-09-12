import SwiftUI

/// Standalone status pill — for places outside a `List` row, where the native
/// `.badge()` modifier below doesn't apply (e.g. a detail screen's header).
struct RequestStatusBadge: View {
    let status: RequestStatus

    var body: some View {
        Label(status.displayName, systemImage: status.symbolName)
            .font(.caption.weight(.medium))
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .foregroundStyle(Self.color(for: status))
            .background(Self.color(for: status).opacity(0.15), in: .capsule)
    }

    static func color(for status: RequestStatus) -> Color {
        switch status {
        case .pending: return .orange
        case .completed: return .green
        case .canceled: return .secondary
        case .reported: return .red
        }
    }

    /// Styled `Text` for the native `List` row `.badge()` modifier — matches system
    /// badges (Mail, Reminders) instead of a hand-rolled capsule.
    static func badgeText(for status: RequestStatus) -> Text {
        Text(status.displayName).foregroundStyle(color(for: status))
    }
}
