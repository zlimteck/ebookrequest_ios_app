import Foundation
import Observation

@MainActor
@Observable
final class DownloadsCacheViewModel {
    private(set) var files: [DownloadsCache.File] = []

    var totalSize: Int64 {
        files.reduce(0) { $0 + $1.size }
    }

    func load() {
        files = DownloadsCache.listFiles().sorted { $0.downloadedAt > $1.downloadedAt }
    }

    func delete(_ file: DownloadsCache.File) {
        DownloadsCache.delete(file)
        load()
    }

    func clearAll() {
        DownloadsCache.clear()
        load()
    }
}
