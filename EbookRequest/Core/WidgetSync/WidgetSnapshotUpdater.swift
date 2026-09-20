import Foundation
import UIKit
import WidgetKit

/// Keeps the widget's "latest completed books" in step with the requests list — called after
/// every successful load of Mes demandes, since that's the screen that knows when a book has
/// arrived. Merges into the existing snapshot rather than replacing it: the reading-progress
/// half is still written by `ProfileViewModel`.
enum WidgetSnapshotUpdater {
    private static let maxBooks = 3
    private static let coverMaxDimension: CGFloat = 240

    static func update(with requests: [BookRequest]) async {
        let completed = requests
            .filter { $0.status == .completed && $0.hasDownloadableContent }
            .sorted { ($0.completedAt ?? $0.createdAt) > ($1.completedAt ?? $1.createdAt) }
            .prefix(maxBooks)

        var books: [WidgetSnapshot.CompletedBook] = []
        for request in completed {
            let filename = await storeCover(for: request)
            books.append(.init(id: request.id, title: request.title, author: request.author, coverFilename: filename))
        }
        pruneCovers(keeping: Set(books.compactMap(\.coverFilename)))

        let previous = WidgetSharedStore.loadSnapshot()
        let snapshot = WidgetSnapshot(
            pendingRequestsCount: requests.filter { $0.status == .pending }.count,
            currentlyReading: previous?.currentlyReading,
            updatedAt: Date(),
            recentCompleted: books
        )
        WidgetSharedStore.save(snapshot)
        WidgetCenter.shared.reloadAllTimelines()
    }

    /// Downloads and downscales the cover once per request (later updates reuse the file).
    private static func storeCover(for request: BookRequest) async -> String? {
        guard let directory = WidgetCoverStore.directory else { return nil }
        let filename = "\(request.id).jpg"
        let destination = directory.appendingPathComponent(filename)
        if FileManager.default.fileExists(atPath: destination.path) { return filename }
        guard let url = request.thumbnail.secureImageURL,
              let (data, _) = try? await URLSession.shared.data(from: url),
              let image = UIImage(data: data) else { return nil }

        let scale = min(1, coverMaxDimension / max(image.size.width, image.size.height))
        let size = CGSize(width: image.size.width * scale, height: image.size.height * scale)
        let resized = UIGraphicsImageRenderer(size: size).jpegData(withCompressionQuality: 0.8) { _ in
            image.draw(in: CGRect(origin: .zero, size: size))
        }
        do {
            try resized.write(to: destination)
            return filename
        } catch {
            return nil
        }
    }

    private static func pruneCovers(keeping keep: Set<String>) {
        guard let directory = WidgetCoverStore.directory,
              let files = try? FileManager.default.contentsOfDirectory(atPath: directory.path) else { return }
        for file in files where !keep.contains(file) {
            try? FileManager.default.removeItem(at: directory.appendingPathComponent(file))
        }
    }
}
