import SwiftUI
import UIKit

/// "Voir sur…" buttons for a request's detail screen — mirrors the web's `BookPreviewModal`
/// link row (not `UserDashboard`'s single best-link icon, which has less room to work with):
/// the connector source link (if any and allowed), the stored `link` if it isn't already one of
/// the two dedicated buttons below, then Google Books and Hardcover (always present, falling
/// back to a search when nothing is stored). Horizontally scrollable since four buttons don't
/// reliably fit one line at larger Dynamic Type sizes.
///
/// Real `Button(.bordered)` + `.tint(AppTheme.brand)`, not a hand-rolled capsule — same control
/// "Envoyer par email" already uses elsewhere on this screen, so these pick up the system's own
/// iOS 26 Liquid Glass rendering instead of a flat fill that read as unstyled plain text (a
/// `AppTheme.cardBorder.opacity(0.5)` background was close to invisible against the dark
/// background — the first version of this row looked like bare text, caught in review).
struct InfoLinksRow: View {
    struct Item: Identifiable {
        let label: String
        let url: URL
        var id: String { url.absoluteString }
    }

    let items: [Item]

    /// - Parameters:
    ///   - showsSourceLink: whether the connector button (Valentine/Fourtoutici) should appear
    ///     at all — callers decide this themselves since the rule differs (a user only sees their
    ///     own Valentine account's link, Fourtoutici has no account gating, and an admin sees
    ///     everything regardless).
    static func items(for request: BookRequest, showsSourceLink: Bool) -> [Item] {
        var items: [Item] = []
        if showsSourceLink, let sourceLink = request.sourceLink, !sourceLink.isEmpty,
           let label = request.sourceConnectorLabel, let url = URL(string: sourceLink) {
            items.append(Item(label: label, url: url))
        }
        if !request.link.isEmpty, !InfoLinkSource.isCoveredByDedicatedButton(request.link), let url = URL(string: request.link) {
            items.append(Item(label: InfoLinkSource.label(for: request.link), url: url))
        }
        if let url = InfoLinkSource.googleBooksURL(existingLink: request.link, title: request.title, author: request.author) {
            items.append(Item(label: "Google Books", url: url))
        }
        if let url = InfoLinkSource.hardcoverURL(existingLink: request.link, title: request.title, author: request.author) {
            items.append(Item(label: "Hardcover", url: url))
        }
        return items
    }

    var body: some View {
        if !items.isEmpty {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(items) { item in
                        Button {
                            UIApplication.shared.open(item.url)
                        } label: {
                            Text(item.label).lineLimit(1)
                        }
                        .buttonStyle(.bordered)
                        .tint(AppTheme.brand)
                        .controlSize(.small)
                    }
                }
            }
        }
    }
}
