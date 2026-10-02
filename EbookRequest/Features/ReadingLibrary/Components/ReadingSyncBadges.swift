import SwiftUI

/// Per-book sync badges for the Bibliothèque — Hardcover (`ReadingEntry.hardcoverSync`) and
/// Calibre-Web (`ReadingEntry.linkedRequest.calibrePush`), mirroring the web's `ReadingPage`
/// badges. Each one only exists once a sync was actually attempted for that book (no "never
/// synced" placeholder), same as the web.
struct ReadingSyncBadges: View {
    let entry: ReadingEntry
    /// Compact (icon only, for list rows) vs. explained (label + error text, for the detail screen,
    /// where there's no hover tooltip to carry that message the way the web has).
    var showsDetails = false
    /// Detail screen only: when set, a Calibre-Web badge in the `partial`/`failed` state becomes a
    /// button leading to the "Corriger les étagères" flow (the server supports retrying just the
    /// shelves without re-uploading the book). Hardcover has no equivalent fix flow, so its
    /// failures stay informational.
    var onFixCalibre: (() -> Void)?

    private enum Service {
        case hardcover, calibre

        var name: String {
            switch self {
            case .hardcover: "Hardcover"
            case .calibre: "Calibre-Web"
            }
        }

        var symbol: String {
            switch self {
            case .hardcover: "book.closed.fill"
            case .calibre: "books.vertical.fill"
            }
        }
    }

    /// Checked before building any container at all — an `HStack`/`VStack` with no visible
    /// children is still a real (zero-size) subview, so its parent would still add spacing around
    /// it. Rendering nothing for a never-synced book keeps rows and the detail header untouched.
    private var hasAnyBadge: Bool {
        entry.hardcoverSyncState != nil || entry.calibreSyncState != nil
    }

    var body: some View {
        if hasAnyBadge {
            if showsDetails {
                VStack(alignment: .leading, spacing: 8) {
                    detailRow(.hardcover, state: entry.hardcoverSyncState, error: entry.hardcoverSync?.error)
                    detailRow(
                        .calibre, state: entry.calibreSyncState, error: entry.linkedRequest?.calibrePush?.error,
                        fixAction: onFixCalibre
                    )
                }
            } else {
                HStack(spacing: 6) {
                    badge(.hardcover, state: entry.hardcoverSyncState)
                    badge(.calibre, state: entry.calibreSyncState)
                }
            }
        }
    }

    @ViewBuilder
    private func badge(_ service: Service, state: SyncBadgeState?) -> some View {
        if let state {
            HStack(spacing: 3) {
                Image(systemName: service.symbol)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(AppTheme.textSecondary)
                Image(systemName: Self.stateSymbol(state))
                    .font(.system(size: 8, weight: .heavy))
                    .foregroundStyle(Self.stateColor(state))
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 3)
            .background(Capsule().fill(AppTheme.cardBorder.opacity(0.5)))
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Self.summary(service.name, state))
        }
    }

    @ViewBuilder
    private func detailRow(_ service: Service, state: SyncBadgeState?, error: String?, fixAction: (() -> Void)? = nil) -> some View {
        if let state {
            let content = VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 8) {
                    badge(service, state: state)
                    Text(Self.summary(service.name, state))
                        .font(.caption)
                        .foregroundStyle(AppTheme.textSecondary)
                    if fixAction != nil, state != .success {
                        Image(systemName: "chevron.right")
                            .font(.system(size: 9, weight: .semibold))
                            .foregroundStyle(AppTheme.textTertiary)
                    }
                }
                if state != .success {
                    Text(error?.isEmpty == false ? error! : "Erreur inconnue")
                        .font(.caption2)
                        .foregroundStyle(Self.stateColor(state))
                }
            }

            if let fixAction, state != .success {
                Button(action: fixAction) { content.contentShape(Rectangle()) }
                    .buttonStyle(.plain)
                    .accessibilityHint("Ouvre la correction des étagères")
            } else {
                content
            }
        }
    }

    private static func stateSymbol(_ state: SyncBadgeState) -> String {
        switch state {
        case .success: "checkmark"
        case .partial: "exclamationmark"
        case .failed: "xmark"
        }
    }

    private static func stateColor(_ state: SyncBadgeState) -> Color {
        switch state {
        case .success: AppTheme.statusGreen
        case .partial: AppTheme.statusOrange
        case .failed: AppTheme.statusRed
        }
    }

    private static func summary(_ serviceName: String, _ state: SyncBadgeState) -> String {
        switch state {
        case .success: "Synchronisé avec \(serviceName)"
        case .partial: "Synchronisé avec \(serviceName) (étagère non assignée)"
        case .failed: "Échec de synchro \(serviceName)"
        }
    }
}
