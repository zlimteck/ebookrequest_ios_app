import SwiftUI

extension Color {
    /// Parses a `"RRGGBB"` or `"#RRGGBB"` hex string — used for the achievements tier colors,
    /// which the server hands over as fixed hex values rather than named theme tokens (they're
    /// meant to look the same regardless of the app's own light/dark palette).
    init(hex: String) {
        var sanitized = hex.trimmingCharacters(in: .whitespacesAndNewlines)
        if sanitized.hasPrefix("#") { sanitized.removeFirst() }
        var value: UInt64 = 0
        Scanner(string: sanitized).scanHexInt64(&value)
        let r = Double((value >> 16) & 0xFF) / 255
        let g = Double((value >> 8) & 0xFF) / 255
        let b = Double(value & 0xFF) / 255
        self.init(red: r, green: g, blue: b)
    }
}
