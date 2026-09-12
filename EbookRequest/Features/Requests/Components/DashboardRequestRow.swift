import SwiftUI

/// Dashboard-style request row — poster, solid status pill, title/author — used inside
/// a `.dashboardCard()` container in the redesigned "Mes demandes" list.
struct DashboardRequestRow: View {
    let request: BookRequest
    var username: String? = nil

    var body: some View {
        HStack(spacing: 12) {
            AsyncImage(url: request.thumbnail.secureImageURL) { phase in
                if let image = phase.image {
                    image.resizable().aspectRatio(contentMode: .fill)
                } else {
                    Image(systemName: "book.closed.fill")
                        .foregroundStyle(AppTheme.textTertiary)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
            .frame(width: 48, height: 66)
            .background(AppTheme.imagePlaceholderFill, in: .rect(cornerRadius: 8))
            .clipShape(.rect(cornerRadius: 8))

            VStack(alignment: .leading, spacing: 6) {
                RequestStatusPill(status: request.status)
                Text(request.title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(AppTheme.textPrimary)
                    .lineLimit(1)
                Text(request.author)
                    .font(.caption)
                    .foregroundStyle(AppTheme.textSecondary)
                    .lineLimit(1)
                if let username {
                    Text("par \(username)")
                        .font(.caption2)
                        .foregroundStyle(AppTheme.textTertiary)
                        .lineLimit(1)
                }
            }

            Spacer()

            if request.unseenCommentsCount > 0 {
                Label("\(request.unseenCommentsCount)", systemImage: "bubble.left.fill")
                    .font(.caption2)
                    .foregroundStyle(AppTheme.brand)
            }
        }
    }
}
