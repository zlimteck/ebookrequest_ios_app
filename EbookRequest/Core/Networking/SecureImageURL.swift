import Foundation

extension String {
    /// Google Books cover thumbnails come back as `http://`, which App Transport Security
    /// blocks by default (no exception domain configured, and none should be — this just
    /// upgrades the one field that needs it).
    var secureImageURL: URL? {
        guard hasPrefix("http://") else { return URL(string: self) }
        return URL(string: "https://" + dropFirst("http://".count))
    }
}
