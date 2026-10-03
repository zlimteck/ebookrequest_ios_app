import Foundation

/// Swift port of the web's `frontend/src/utils/infoLinkSource.js` (added server-side 2026-10-03
/// alongside `BookRequest.sourceLink`/`sourceConnector`) — same domain-sniffing rules and the
/// same Google Books/Hardcover search fallback when no direct link is stored, so "Voir sur…"
/// buttons behave identically on both clients.
enum InfoLinkSource {
    /// A human label for an arbitrary stored `link`, guessed from its domain — used directly as
    /// a button's own text (`InfoLinksRow`), not interpolated into a sentence, so the
    /// unrecognized-domain fallback reads as a standalone word ("Fiche"), not "la fiche". Never
    /// claims "Google Books" for an unrecognized domain — that would be actively misleading.
    static func label(for link: String) -> String {
        guard !link.isEmpty else { return "Google Books" }
        if link.contains("hardcover.app") { return "Hardcover" }
        if link.contains("openlibrary.org") { return "Open Library" }
        if link.contains("play.google.com") { return "Google Play Livres" }
        // Amazon's own shortened domains (`amzn.to`, `amzn.eu`...) — the Share Extension's
        // `extractLink` often captures exactly one of these instead of the canonical
        // `amazon.fr/…` URL, since that's what iOS's share sheet hands over for an Amazon
        // product page on mobile. Without this, every such request showed the generic "Fiche"
        // fallback instead of "Amazon".
        if link.contains("amazon.") || link.contains("amzn.") { return "Amazon" }
        if link.contains("fnac.") { return "Fnac" }
        if link.contains("google.com") || link.contains("books.google") { return "Google Books" }
        return "Fiche"
    }

    private static func isGoogleBooksLink(_ link: String) -> Bool {
        !link.isEmpty && (link.contains("google.com") || link.contains("books.google"))
    }

    private static func isHardcoverLink(_ link: String) -> Bool {
        !link.isEmpty && link.contains("hardcover.app")
    }

    /// The request's own `link` if it's already a Google Books one, otherwise a search —
    /// always returns something, even for a request created via direct search with no stored
    /// link at all (the common case for Valentine/Fourtoutici requests before metadata recovery).
    static func googleBooksURL(existingLink: String, title: String, author: String) -> URL? {
        if isGoogleBooksLink(existingLink), let url = URL(string: existingLink) { return url }
        return searchURL(host: "www.google.com", path: "/search", queryName: "q", extra: [URLQueryItem(name: "tbm", value: "bks")], title: title, author: author)
    }

    /// Same idea for Hardcover.
    static func hardcoverURL(existingLink: String, title: String, author: String) -> URL? {
        if isHardcoverLink(existingLink), let url = URL(string: existingLink) { return url }
        return searchURL(host: "hardcover.app", path: "/search", queryName: "q", extra: [], title: title, author: author)
    }

    private static func searchURL(host: String, path: String, queryName: String, extra: [URLQueryItem], title: String, author: String) -> URL? {
        var components = URLComponents()
        components.scheme = "https"
        components.host = host
        components.path = path
        let query = "\(title) \(author)".trimmingCharacters(in: .whitespaces)
        components.queryItems = extra + [URLQueryItem(name: queryName, value: query)]
        return components.url
    }

    /// True if `link` is already shown by one of the two dedicated buttons above — avoids
    /// displaying the same link a second time under a generic "Voir sur la fiche" button.
    static func isCoveredByDedicatedButton(_ link: String) -> Bool {
        isGoogleBooksLink(link) || isHardcoverLink(link)
    }
}
