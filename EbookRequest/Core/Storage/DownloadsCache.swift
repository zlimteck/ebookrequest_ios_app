import Foundation

/// Shared home for locally-cached book downloads — used by `BookDownloadViewModel` (which writes
/// here) and `DownloadsCacheView` (which lists/clears it), so both agree on where files live
/// without duplicating the directory logic.
enum DownloadsCache {
    struct File: Identifiable {
        let url: URL
        let size: Int64
        let downloadedAt: Date
        let requestId: String

        var id: String { url.path }
        var name: String { url.lastPathComponent }
    }

    /// Title/cover for a downloaded file's request — recorded by `BookDownloadViewModel` at
    /// download time since the cache directory itself only has a filename to go on, with no way
    /// to fetch a request's thumbnail back from the server once it might be deleted/completed.
    struct Metadata: Codable {
        let title: String
        let thumbnail: String
    }

    static var directory: URL {
        let directory = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Downloads", isDirectory: true)
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory
    }

    private static var metadataFileURL: URL {
        FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("DownloadsMetadata.json")
    }

    static func listFiles() -> [File] {
        let keys: Set<URLResourceKey> = [.fileSizeKey, .contentModificationDateKey]
        let urls = (try? FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: Array(keys))) ?? []
        return urls.compactMap { url in
            guard let values = try? url.resourceValues(forKeys: keys), let size = values.fileSize else { return nil }
            // Filenames are written as "<requestId>-<fallbackFilename>" (`BookDownloadViewModel`)
            // — a Mongo ObjectId never contains a hyphen, so the prefix up to the first one is it.
            let requestId = String(url.lastPathComponent.prefix { $0 != "-" })
            return File(url: url, size: Int64(size), downloadedAt: values.contentModificationDate ?? .distantPast, requestId: requestId)
        }
    }

    /// Prefixed match (`"<requestId>-"`), not a full expected filename — the extension is only
    /// known once a real download completes (see `BookDownloadViewModel.relocate`, which now
    /// names the file after the server's actual `Content-Disposition`, not a guess), so it can't
    /// be predicted ahead of time. Shared by `BookDownloadViewModel` (its own "already
    /// downloaded?" check) and `ProfileView` (deciding whether "En cours de lecture" can jump
    /// straight into the reader or needs to go through the entry's detail screen to download
    /// first).
    static func existingFile(requestId: String) -> URL? {
        let prefix = "\(requestId)-"
        return listFiles().first { $0.url.lastPathComponent.hasPrefix(prefix) }?.url
    }

    static func delete(_ file: File) {
        try? FileManager.default.removeItem(at: file.url)
    }

    static func clear() {
        listFiles().forEach(delete)
    }

    static func metadata(for requestId: String) -> Metadata? {
        loadMetadata()[requestId]
    }

    static func recordMetadata(requestId: String, title: String, thumbnail: String) {
        guard !title.isEmpty else { return }
        var all = loadMetadata()
        all[requestId] = Metadata(title: title, thumbnail: thumbnail)
        saveMetadata(all)
    }

    private static func loadMetadata() -> [String: Metadata] {
        guard let data = try? Data(contentsOf: metadataFileURL),
              let decoded = try? JSONDecoder().decode([String: Metadata].self, from: data) else { return [:] }
        return decoded
    }

    private static func saveMetadata(_ all: [String: Metadata]) {
        guard let data = try? JSONEncoder().encode(all) else { return }
        try? data.write(to: metadataFileURL)
    }
}
