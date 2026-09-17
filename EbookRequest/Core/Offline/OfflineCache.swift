import Foundation

/// Lightweight read-only disk cache for "last known good" data — Requests list, Reading
/// library, Profile stats — shown as a fallback when a fresh load fails and there's no network.
/// Not a sync engine: write-through after every successful load, read-through only on failure.
/// Uses its own encode/decode round-trip (plain `.iso8601`, no fractional-seconds handling
/// needed since this never talks to the server, only to itself) — separate from
/// `APIClient`'s decoder, which must match the server's actual date format.
enum OfflineCache {
    private static var directory: URL {
        let dir = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("OfflineCache", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    private struct Envelope<T: Codable>: Codable {
        let value: T
        let updatedAt: Date
    }

    private static let encoder: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        return encoder
    }()

    private static let decoder: JSONDecoder = {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }()

    static func save<T: Codable>(_ value: T, key: String) {
        let envelope = Envelope(value: value, updatedAt: Date())
        guard let data = try? encoder.encode(envelope) else { return }
        try? data.write(to: directory.appendingPathComponent(key))
    }

    static func load<T: Codable>(_ type: T.Type, key: String) -> (value: T, updatedAt: Date)? {
        guard let data = try? Data(contentsOf: directory.appendingPathComponent(key)),
              let envelope = try? decoder.decode(Envelope<T>.self, from: data)
        else { return nil }
        return (envelope.value, envelope.updatedAt)
    }
}
