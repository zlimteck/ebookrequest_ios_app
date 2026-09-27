import SwiftUI
import UIKit

/// Renders `AchievementShareCard` off-screen into a `UIImage` (via `ImageRenderer`, not a live
/// view) so it can go through `ShareLink` — the card itself is never shown on screen directly,
/// only its rendered snapshot.
struct AchievementShareSheet: View {
    let item: AchievementShareItem
    @Environment(\.dismiss) private var dismiss
    @Environment(\.displayScale) private var displayScale
    @State private var renderedImage: UIImage?

    var body: some View {
        ZStack {
            DashboardBackground()

            VStack(spacing: 20) {
                if let renderedImage {
                    Image(uiImage: renderedImage)
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(maxWidth: 320)
                        .clipShape(.rect(cornerRadius: 24))
                        .shadow(color: item.accentColor.opacity(0.4), radius: 20, y: 10)
                } else {
                    ProgressView().tint(AppTheme.brand)
                }
            }
            .padding(20)
        }
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Fermer") { dismiss() }
            }
            ToolbarItem(placement: .primaryAction) {
                if let renderedImage {
                    ShareLink(
                        item: Image(uiImage: renderedImage),
                        preview: SharePreview(item.category.label, image: Image(uiImage: renderedImage))
                    ) {
                        Label("Partager", systemImage: "square.and.arrow.up")
                            .labelStyle(.iconOnly)
                            .font(.system(size: 17, weight: .semibold))
                    }
                }
            }
        }
        .task { render() }
    }

    @MainActor
    private func render() {
        let renderer = ImageRenderer(content: AchievementShareCard(item: item))
        renderer.scale = displayScale
        renderedImage = renderer.uiImage
    }
}
