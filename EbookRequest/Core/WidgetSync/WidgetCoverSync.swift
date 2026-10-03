import Foundation
import UIKit

/// Downloads and caches a small cover thumbnail into the App Group container
/// (`WidgetCoverStore`, shared with the widget extension), for any widget row that wants one —
/// originally only "prêts à lire" (`WidgetSnapshotUpdater`) had covers, "en attente" and "en
/// cours de lecture" showed a generic book icon instead purely because nothing populated a
/// filename for them. Factored out so both writers (`WidgetSnapshotUpdater`, triggered by
/// Demandes; `ProfileViewModel`, triggered by Profil) share the exact same download/resize/
/// prune logic rather than each having their own slightly-different copy.
///
/// App-target only, not shared with the widget extension target — the extension only ever
/// *reads* these files (`WidgetCoverStore.imageData(filename:)`, already in the shared
/// `Core/Widget` sources), it never needs to download or write one itself.
enum WidgetCoverSync {
    private static let maxDimension: CGFloat = 240

    /// `id` should be stable per book across calls (a `BookRequest`/`ReadingEntry` id) — reused
    /// as the cached filename so a repeat call for the same book is a cheap disk check, not a
    /// re-download.
    static func storeCover(id: String, thumbnail: String) async -> String? {
        guard let directory = WidgetCoverStore.directory else { return nil }
        let filename = "\(id).jpg"
        let destination = directory.appendingPathComponent(filename)
        if FileManager.default.fileExists(atPath: destination.path) { return filename }
        guard let url = thumbnail.secureImageURL,
              let (data, _) = try? await URLSession.shared.data(from: url),
              let image = UIImage(data: data) else { return nil }

        let scale = min(1, maxDimension / max(image.size.width, image.size.height))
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

    /// Deletes any cached cover file not in `keep` — callers pass the union of their own
    /// freshly-written filenames *and* whatever the other writer last left behind (each writer
    /// only ever touches its own slice of the snapshot, so neither can compute the full "still
    /// needed" set alone without the other's leftovers being passed in too).
    static func pruneCovers(keeping keep: Set<String>) {
        guard let directory = WidgetCoverStore.directory,
              let files = try? FileManager.default.contentsOfDirectory(atPath: directory.path) else { return }
        for file in files where !keep.contains(file) {
            try? FileManager.default.removeItem(at: directory.appendingPathComponent(file))
        }
    }
}
