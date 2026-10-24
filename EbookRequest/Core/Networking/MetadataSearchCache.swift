import Foundation

/// Session-lifetime, in-memory cache for read-only Google Books lookups. Request/reading-library
/// detail screens (Demandes, Bibliothèque, Admin) each independently re-run their own metadata
/// search on every appearance — missing-cover suggestion, résumé enrichment — so reopening the
/// same book twice in a session otherwise repeats a call that returns the exact same data. The
/// server itself only caches `/api/books/search` for 5 minutes and doesn't cache
/// `/api/requests/:id/metadata-candidates` at all, so this is the only thing preventing a
/// needless round-trip past that window. Cleared on app relaunch; no TTL, since a book's Google
/// Books data doesn't meaningfully change within a session.
actor MetadataSearchCache<Value: Sendable> {
    private var storage: [String: Value] = [:]

    func value(for key: String) -> Value? {
        storage[key]
    }

    func store(_ value: Value, for key: String) {
        storage[key] = value
    }

    func invalidate(_ key: String) {
        storage.removeValue(forKey: key)
    }
}

extension MetadataSearchCache where Value == [GoogleBookResult] {
    static let googleBooksSearch = MetadataSearchCache<[GoogleBookResult]>()
}

extension MetadataSearchCache where Value == [MetadataCandidate] {
    static let requestMetadataCandidates = MetadataSearchCache<[MetadataCandidate]>()
}

/// Raw image bytes, not `UIImage` — `UIImage` isn't `Sendable`, and `AuthorAvatar` needs the byte
/// count anyway to tell a real photo apart from Open Library's blank placeholder (see its own doc
/// comment). Session-lifetime, same reasoning as the rest of this file: an author's photo doesn't
/// change within a session, and "Suivis"/"Suggestions"/the search sheet each independently render
/// the same author's avatar, so without this every re-render re-fetched it from Open Library.
extension MetadataSearchCache where Value == Data {
    static let authorPhoto = MetadataSearchCache<Data>()
}
