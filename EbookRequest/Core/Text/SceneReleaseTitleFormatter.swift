import Foundation

/// Display-only cleanup for scene/P2P release titles (Prowlarr), e.g.
/// "Frieren.Anthologie.T01.TSUKASA.ABE.FRENCH.[CBZ]-ebdz" → "Frieren Anthologie T01". Ported
/// from the server's `formatDisplayTitle` (`frontend/src/utils/formatTitle.js`) so both clients
/// render the same way — purely cosmetic, never used for matching or search, the stored
/// `BookRequest.title` always keeps the raw release name.
enum SceneReleaseTitleFormatter {
    static func displayTitle(_ title: String) -> String {
        // No "word.word" dotted run: not a scene release, leave as-is (normal FR titles).
        guard title.contains("."),
              title.range(of: #"\.[A-Za-z0-9]"#, options: .regularExpression) != nil else {
            return title
        }

        var cleaned = title
        cleaned = cleaned.replacingOccurrences(of: #"\[[^\]]*\]"#, with: " ", options: .regularExpression)
        cleaned = cleaned.replacingOccurrences(of: #"-[a-zA-Z0-9]+$"#, with: " ", options: .regularExpression)
        cleaned = cleaned.replacingOccurrences(of: #"[._]+"#, with: " ", options: .regularExpression)
        cleaned = cleaned.replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
        cleaned = cleaned.trimmingCharacters(in: .whitespaces)

        // Cut everything after the volume marker (author/language/format follow it, not
        // reliably distinguishable word-by-word from the real title).
        if let tomeRange = cleaned.range(of: #"\b(T|Tome|Vol|Volume)\.?\s?\d+\b"#, options: [.regularExpression, .caseInsensitive]) {
            let result = String(cleaned[..<tomeRange.upperBound])
            return result.isEmpty ? title : result
        }

        // No volume marker: "Title.First.Last.Year.Lang..." — the 2 words right before the
        // year are the author, not part of the title.
        if let yearRange = cleaned.range(of: #"\b(19|20)\d{2}\b"#, options: .regularExpression) {
            let before = cleaned[..<yearRange.lowerBound]
                .split(separator: " ", omittingEmptySubsequences: true)
            if before.count >= 3 {
                let result = before.dropLast(2).joined(separator: " ")
                return result.isEmpty ? title : result
            }
        }

        return cleaned.isEmpty ? title : cleaned
    }
}
