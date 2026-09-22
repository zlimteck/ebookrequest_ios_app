import UIKit
import SwiftUI
import UniformTypeIdentifiers

/// Entry point declared as `NSExtensionPrincipalClass` — share extensions still need a UIKit
/// host even for SwiftUI content, since there's no SwiftUI `App` extension point for this kind
/// of `NSExtension`.
final class ShareViewController: UIViewController {
    override func viewDidLoad() {
        super.viewDidLoad()
        Task { await loadSharedContentAndEmbed() }
    }

    private func loadSharedContentAndEmbed() async {
        var sharedLink = ""
        var rawTitleCandidate = ""

        if let items = extensionContext?.inputItems as? [NSExtensionItem] {
            for item in items {
                if rawTitleCandidate.isEmpty, let contentText = item.attributedContentText?.string, !contentText.isEmpty {
                    rawTitleCandidate = contentText
                }
                guard let attachments = item.attachments else { continue }
                for provider in attachments {
                    if sharedLink.isEmpty, provider.hasItemConformingToTypeIdentifier(UTType.url.identifier) {
                        if let url = await Self.loadURL(from: provider, typeIdentifier: UTType.url.identifier) {
                            sharedLink = url.absoluteString
                        }
                    } else if rawTitleCandidate.isEmpty, provider.hasItemConformingToTypeIdentifier(UTType.plainText.identifier) {
                        if let text = await Self.loadString(from: provider, typeIdentifier: UTType.plainText.identifier) {
                            rawTitleCandidate = text
                        }
                    }
                }
            }
        }

        // Whatever text we ended up with as a title candidate — whether from `attributedContentText`
        // or a plain-text attachment — may itself contain the URL (most third-party apps, e.g.
        // Amazon, share one string like "Regarde ce livre : https://amzn.to/x" with no separate
        // `UTType.url` attachment at all), so this always runs, not just on the plain-text path.
        let (extractedLink, sharedTitle) = extractLink(from: rawTitleCandidate)
        if sharedLink.isEmpty, let extractedLink { sharedLink = extractedLink }

        embedSwiftUI(link: sharedLink, title: sharedTitle)
    }

    /// Splits a shared string into its first URL (if any) and the leftover text, trimmed of the
    /// URL and surrounding punctuation/whitespace — e.g. "Regarde ce livre : https://amzn.to/x"
    /// becomes `("https://amzn.to/x", "Regarde ce livre")`.
    private func extractLink(from text: String) -> (link: String?, remainingText: String) {
        guard let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue),
              let match = detector.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
              let range = Range(match.range, in: text) else {
            return (nil, text.trimmingCharacters(in: .whitespacesAndNewlines))
        }
        let link = String(text[range])
        var remaining = text
        remaining.removeSubrange(range)
        let trimmedRemaining = remaining.trimmingCharacters(in: CharacterSet.whitespacesAndNewlines.union(CharacterSet(charactersIn: ":-|")))
        return (link, trimmedRemaining)
    }

    private func embedSwiftUI(link: String, title: String) {
        let content = ShareComposeView(initialLink: link, initialTitle: title) { [weak self] in
            self?.extensionContext?.completeRequest(returningItems: nil)
        } onCancel: { [weak self] in
            self?.extensionContext?.cancelRequest(withError: NSError(domain: "EbookRequestShare", code: 0))
        }
        let hosting = UIHostingController(rootView: content)
        addChild(hosting)
        hosting.view.frame = view.bounds
        hosting.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        view.addSubview(hosting.view)
        hosting.didMove(toParent: self)
    }

    /// `NSItemProvider.loadItem(forTypeIdentifier:options:)`'s async bridge hands back `any
    /// NSSecureCoding`, which isn't `Sendable` — casting it to `URL` right inside the completion
    /// handler (same isolation domain as the callback) and resuming with that instead keeps only
    /// a `Sendable` value crossing the continuation boundary.
    private static func loadURL(from provider: NSItemProvider, typeIdentifier: String) async -> URL? {
        await withCheckedContinuation { continuation in
            provider.loadItem(forTypeIdentifier: typeIdentifier, options: nil) { data, _ in
                continuation.resume(returning: data as? URL)
            }
        }
    }

    private static func loadString(from provider: NSItemProvider, typeIdentifier: String) async -> String? {
        await withCheckedContinuation { continuation in
            provider.loadItem(forTypeIdentifier: typeIdentifier, options: nil) { data, _ in
                continuation.resume(returning: data as? String)
            }
        }
    }
}
