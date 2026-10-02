import SwiftUI

struct ReadingEntryRow: View {
    let entry: ReadingEntry

    var body: some View {
        HStack(spacing: 12) {
            AsyncImage(url: entry.thumbnail.secureImageURL) { phase in
                if let image = phase.image {
                    image.resizable().aspectRatio(contentMode: .fill)
                } else {
                    Image(systemName: "book.closed.fill")
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
            .frame(width: 44, height: 60)
            .background(AppTheme.imagePlaceholderFill, in: .rect(cornerRadius: 6))
            .clipShape(.rect(cornerRadius: 6))

            VStack(alignment: .leading, spacing: 4) {
                Text(entry.title).font(.body.weight(.medium)).foregroundStyle(AppTheme.textPrimary).lineLimit(2)
                Text(entry.author).font(.subheadline).foregroundStyle(AppTheme.textSecondary).lineLimit(1)

                if entry.status == .read, entry.rating > 0 {
                    RatingView(rating: entry.rating, size: 11)
                } else if entry.status == .unread, entry.readingProgress > 0 {
                    ProgressView(value: Double(entry.readingProgress), total: 100)
                        .tint(AppTheme.brand)
                        .frame(maxWidth: 120)
                }
            }

            Spacer()

            ReadingSyncBadges(entry: entry)

            if entry.source == .request {
                Image(systemName: "link")
                    .font(.caption)
                    .foregroundStyle(AppTheme.textTertiary)
            }
        }
    }
}

struct RatingView: View {
    let rating: Int
    var size: CGFloat = 14

    var body: some View {
        HStack(spacing: 2) {
            ForEach(1...5, id: \.self) { star in
                Image(systemName: star <= rating ? "star.fill" : "star")
                    .font(.system(size: size))
                    .foregroundStyle(.white)
                    // Without this, VoiceOver reads each SF Symbol's own implicit label
                    // ("star", "star, filled" x5) instead of anything meaningful — hidden here,
                    // replaced by one accessible value on the whole row below.
                    .accessibilityHidden(true)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(rating == 0 ? "Aucune note" : "Note : \(rating) étoile\(rating > 1 ? "s" : "") sur 5")
    }
}
