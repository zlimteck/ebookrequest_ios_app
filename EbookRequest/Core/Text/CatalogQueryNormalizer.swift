import Foundation

/// Turns whatever a share sheet hands over (a product-page title full of retailer noise, a URL,
/// or both) into something a catalogue search (`/api/books/search`: Google Books with a
/// Hardcover fallback) can match reliably, and ranks the results afterwards.
enum CatalogQueryNormalizer {
    // MARK: ISBN

    /// An exact ISBN beats any text matching. Amazon's `/dp/<ASIN>` is the ISBN-10 itself for
    /// print books (Kindle editions start with `B0` and never match), and ISBN-13s show up in
    /// many retailer URLs and share texts.
    static func isbn(in texts: [String]) -> String? {
        for text in texts {
            if let match = firstMatch(#"(?:/dp/|/gp/product/|/product/|isbn[=:/ ]*)([0-9]{9}[0-9Xx])(?![0-9A-Za-z])"#, in: text, group: 1),
               isValidISBN10(match) {
                return match.uppercased()
            }
            let digitsOnly = text.replacingOccurrences(of: "-", with: "")
            if let match = firstMatch(#"(?<![0-9])(97[89][0-9]{10})(?![0-9])"#, in: digitsOnly, group: 1),
               isValidISBN13(match) {
                return match
            }
        }
        return nil
    }

    static func isValidISBN10(_ isbn: String) -> Bool {
        let chars = Array(isbn.uppercased())
        guard chars.count == 10 else { return false }
        var sum = 0
        for (index, char) in chars.enumerated() {
            let value: Int
            if char == "X", index == 9 { value = 10 } else if let digit = char.wholeNumberValue { value = digit } else { return false }
            sum += value * (10 - index)
        }
        return sum % 11 == 0
    }

    static func isValidISBN13(_ isbn: String) -> Bool {
        let digits = isbn.compactMap(\.wholeNumberValue)
        guard digits.count == 13 else { return false }
        let sum = digits.enumerated().reduce(0) { $0 + $1.element * ($1.offset % 2 == 0 ? 1 : 3) }
        return sum % 10 == 0
    }

    // MARK: Title cleaning

    private static let retailers = [
        "Amazon(?:\\.(?:fr|com|co\\.uk|de|es|it|ca))?", "Fnac(?:\\.com)?", "Babelio", "Decitre", "Cultura", "Furet du Nord",
        "Goodreads", "BDGest", "Bedetheque", "Bedetheque\\.com", "Booknode", "SensCritique", "Leslibraires\\.fr", "Rakuten",
        "Cdiscount", "Chapitre\\.com", "Momox", "Kobo", "Google Play", "Google Books", "Apple Books", "Hardcover", "Livraddict", "Label Emmaüs",
    ]

    private static let formatNoise = [
        "Format Kindle", "Édition Kindle", "Kindle Edition", "\\(French Edition\\)", "\\(English Edition\\)", "eBook", "Broché", "Relié",
        "Livre de poche", "Poche", "Grand format", "Beau livre", "Coffret", "Audiobook", "Livre audio",
    ]

    static func cleanedTitle(_ raw: String) -> String {
        var text = raw

        text = replace(#"https?://\S+"#, in: text, with: " ")
        // "Regarde ce livre : …", "Découvrez … :" style share-intro phrases
        text = replace(#"(?i)^\s*(?:regarde[zr]?|découvre[zr]?|jette un œil à|check out|look at)\s+(?:ce|cet|cette|ça|this)?\s*(?:livre|produit|book|product)?\s*[:\-–—]?\s*"#, in: text, with: "")
        text = replace(#"(?i)^\s*(?:acheter|achetez|lire)\s+"#, in: text, with: "")

        let retailerAlternation = retailers.joined(separator: "|")
        // "Site : Titre" / "Titre : Site: Livres" / "Titre | Site" / "Titre - Site"
        text = replace("(?i)^\\s*(?:\(retailerAlternation))\\s*[:|\\-–—]\\s*", in: text, with: "")
        text = replace("(?i)\\s*[:|\\-–—]\\s*(?:\(retailerAlternation))\\b.*$", in: text, with: "")
        text = replace("(?i)\\s+(?:sur|chez|on|at)\\s+(?:\(retailerAlternation))\\b.*$", in: text, with: "")

        // Bedetheque-style "… - BD, informations, cotes" and generic trailing category words
        text = replace(#"(?i)\s*[-–—|:]\s*(?:BD|Manga|Comics?|Livres?|Romans?)\s*(?:,\s*informations.*|\s+en\s+\w+)?\s*$"#, in: text, with: "")
        text = replace(#"(?i)\s*,\s*informations,\s*cotes\s*$"#, in: text, with: "")

        for noise in formatNoise {
            text = replace("(?i)\\s*[,\\-–—|:(]?\\s*\(noise)\\)?\\s*$", in: text, with: "")
        }
        text = replace(#"(?i)\s*[-–—|:]\s*Livres?\s*$"#, in: text, with: "")

        text = replace(#"\s+"#, in: text, with: " ")
        return text.trimmingCharacters(in: CharacterSet.whitespacesAndNewlines.union(CharacterSet(charactersIn: ":-–—|,.")))
    }

    // MARK: Ranking

    private static let stopwords: Set<String> = [
        "de", "du", "des", "la", "le", "les", "l", "un", "une", "et", "the", "a", "an", "of", "and", "by", "par", "en", "au", "aux", "d",
    ]

    static func tokens(_ text: String) -> Set<String> {
        let folded = text.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "fr_FR"))
        let words = folded.components(separatedBy: CharacterSet.alphanumerics.inverted).filter { !$0.isEmpty }
        return Set(words.filter { !stopwords.contains($0) })
    }

    /// How well a catalogue entry explains the shared text: most of the entry's title words
    /// appearing in it is what matters, with a smaller bonus when an author word shows up too
    /// (a lot of "Titre de Auteur" shares carry both).
    static func score(shared: String, title: String, authors: [String]) -> Double {
        let sharedTokens = tokens(shared)
        let titleTokens = tokens(title)
        guard !titleTokens.isEmpty, !sharedTokens.isEmpty else { return 0 }
        let titleCoverage = Double(titleTokens.intersection(sharedTokens).count) / Double(titleTokens.count)
        let authorTokens = authors.reduce(into: Set<String>()) { $0.formUnion(tokens($1)) }
        let authorBonus = authorTokens.isDisjoint(with: sharedTokens) ? 0 : 0.3
        let jaccard = Double(titleTokens.intersection(sharedTokens).count) / Double(titleTokens.union(sharedTokens).count)
        return titleCoverage + authorBonus + 0.5 * jaccard
    }

    /// Below this, a top hit is a guess rather than a match, and the raw title is left alone.
    static let confidentScore = 1.0

    // MARK: Helpers

    private static func replace(_ pattern: String, in text: String, with template: String) -> String {
        text.replacingOccurrences(of: pattern, with: template, options: .regularExpression)
    }

    private static func firstMatch(_ pattern: String, in text: String, group: Int) -> String? {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]),
              let match = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
              match.numberOfRanges > group, let range = Range(match.range(at: group), in: text) else { return nil }
        return String(text[range])
    }
}
