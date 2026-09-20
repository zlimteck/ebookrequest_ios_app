import SwiftUI
import UIKit

/// Thin `UIActivityViewController` wrapper for handing a freshly-written temp file (a data
/// export) to the system share sheet — `ShareLink` needs the item up front, but an export only
/// exists after an async download finishes.
struct ActivityShareSheet: UIViewControllerRepresentable {
    let items: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }

    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}

struct ShareableFile: Identifiable {
    let url: URL
    var id: URL { url }
}
