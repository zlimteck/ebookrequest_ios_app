import SwiftUI
import UIKit

/// A `Text` clamped to a few lines with a "Voir plus"/"Voir moins" toggle — used for résumés
/// (request/reading-library detail) that can otherwise push the rest of the screen far down.
/// The toggle only appears when the text actually overflows `lineLimit`, measured via
/// `NSString.boundingRect` rather than assumed from a character-count guess.
struct ExpandableText: View {
    let text: String
    var lineLimit: Int = 4

    @State private var isExpanded = false
    @State private var isTruncated = false

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(text)
                .font(.subheadline)
                .foregroundStyle(AppTheme.textSecondary)
                .lineLimit(isExpanded ? nil : lineLimit)
                .background(GeometryReader { geometry in
                    Color.clear
                        .onAppear { updateTruncation(width: geometry.size.width) }
                        .onChange(of: geometry.size.width) { _, newWidth in
                            updateTruncation(width: newWidth)
                        }
                })

            if isTruncated {
                Button(isExpanded ? "Voir moins" : "Voir plus") {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        isExpanded.toggle()
                    }
                }
                .font(.caption.weight(.semibold))
                .foregroundStyle(AppTheme.brand)
            }
        }
    }

    private func updateTruncation(width: CGFloat) {
        guard width > 0 else { return }
        let font = UIFont.preferredFont(forTextStyle: .subheadline)
        let fullHeight = text.boundingHeight(font: font, width: width)
        let clampedHeight = CGFloat(lineLimit) * font.lineHeight
        isTruncated = fullHeight > clampedHeight + 1
    }
}

private extension String {
    func boundingHeight(font: UIFont, width: CGFloat) -> CGFloat {
        let constraintSize = CGSize(width: width, height: .greatestFiniteMagnitude)
        let attributes: [NSAttributedString.Key: Any] = [.font: font]
        let rect = (self as NSString).boundingRect(
            with: constraintSize,
            options: [.usesLineFragmentOrigin, .usesFontLeading],
            attributes: attributes,
            context: nil
        )
        return rect.height
    }
}
