import SwiftUI

struct RequestRow: View {
    let request: BookRequest

    var body: some View {
        HStack(spacing: 12) {
            AsyncImage(url: request.thumbnail.secureImageURL) { phase in
                if let image = phase.image {
                    image.resizable().aspectRatio(contentMode: .fill)
                } else {
                    Image(systemName: "book.closed.fill")
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
            .frame(width: 44, height: 60)
            .background(.quaternary, in: .rect(cornerRadius: 6))
            .clipShape(.rect(cornerRadius: 6))

            VStack(alignment: .leading, spacing: 4) {
                Text(request.title)
                    .font(.body.weight(.medium))
                    .lineLimit(2)
                Text(request.author)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Spacer()

            if request.unseenCommentsCount > 0 {
                Label("\(request.unseenCommentsCount)", systemImage: "bubble.left.fill")
                    .font(.caption2)
                    .foregroundStyle(.tint)
            }
        }
        .padding(.vertical, 4)
    }
}
