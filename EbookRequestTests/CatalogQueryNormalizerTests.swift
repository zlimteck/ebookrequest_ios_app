import Testing
import Foundation
@testable import EbookRequest_Full

/// `CatalogQueryNormalizer` had never been exercised by anything but manual testing on a handful
/// of real share-sheet inputs (see its doc comment history) despite being regex-heavy and easy to
/// silently regress — one misplaced anchor in `cleanedTitle` and a whole retailer stops matching.
/// Covers each regex family (ISBN extraction/validation, retailer/format noise stripping,
/// tokenization, scoring) with the concrete cases already known to matter, plus edge cases
/// (empty input, no match, ASIN vs. real ISBN-10) that were never actually verified before.
struct CatalogQueryNormalizerTests {
    // MARK: ISBN extraction

    @Test func extractsISBN10FromAmazonDPLink() {
        // 0306406152 — the standard checksum-valid example ISBN-10 from the ISO 2108 spec.
        let found = CatalogQueryNormalizer.isbn(in: ["https://www.amazon.fr/dp/0306406152/ref=sr_1_1"])
        #expect(found == "0306406152")
    }

    @Test func extractsISBN10WithTrailingXChecksum() {
        // 123456789X — checksum-valid (verified: sum of digit×weight ≡ 0 mod 11) with an "X"
        // check digit, exercising the branch real ISBN-10s ending in X need.
        let found = CatalogQueryNormalizer.isbn(in: ["https://www.amazon.com/dp/123456789X"])
        #expect(found == "123456789X")
    }

    @Test func rejectsKindleASINThatLooksLikeAnISBN() {
        // Kindle ASINs share the `/dp/<10 chars>` shape but start with B0 and never pass the
        // ISBN-10 checksum — this is the exact distinction `isbn(in:)` exists to make.
        let found = CatalogQueryNormalizer.isbn(in: ["https://www.amazon.fr/dp/B08XYZ1234/ref=sr"])
        #expect(found == nil)
    }

    @Test func extractsISBN13FromPlainDigitsWithDashes() {
        let found = CatalogQueryNormalizer.isbn(in: ["Le Petit Prince, ISBN 978-2-07-040850-4"])
        #expect(found == "9782070408504")
    }

    @Test func extractsISBN13FromRunOfDigitsNoDashes() {
        let found = CatalogQueryNormalizer.isbn(in: ["9782070408504 disponible en librairie"])
        #expect(found == "9782070408504")
    }

    @Test func returnsNilWhenNoISBNAnywhereInAnyText() {
        let found = CatalogQueryNormalizer.isbn(in: ["Un super livre à lire", "https://exemple.fr/produit/123"])
        #expect(found == nil)
    }

    @Test func checksFirstTextsBeforeLaterOnes() {
        // Two candidate texts (e.g. shared title, then shared URL) — the first valid ISBN found
        // wins, matching the documented "checked in order" behavior.
        let found = CatalogQueryNormalizer.isbn(in: ["978-2-07-040850-4", "978-2-07-036822-8"])
        #expect(found == "9782070408504")
    }

    // MARK: ISBN checksum validation

    @Test func isValidISBN10AcceptsRealISBN() {
        #expect(CatalogQueryNormalizer.isValidISBN10("0306406152"))
    }

    @Test func isValidISBN10AcceptsTrailingXChecksum() {
        #expect(CatalogQueryNormalizer.isValidISBN10("123456789X"))
    }

    @Test func isValidISBN10RejectsWrongLength() {
        #expect(!CatalogQueryNormalizer.isValidISBN10("207040850"))
    }

    @Test func isValidISBN10RejectsBadChecksum() {
        #expect(!CatalogQueryNormalizer.isValidISBN10("2070408505"))
    }

    @Test func isValidISBN10RejectsNonNumericBesidesTrailingX() {
        #expect(!CatalogQueryNormalizer.isValidISBN10("20704085X4"))
    }

    @Test func isValidISBN13AcceptsRealISBN() {
        #expect(CatalogQueryNormalizer.isValidISBN13("9782070408504"))
    }

    @Test func isValidISBN13RejectsWrongLength() {
        #expect(!CatalogQueryNormalizer.isValidISBN13("978207040850"))
    }

    @Test func isValidISBN13RejectsBadChecksum() {
        #expect(!CatalogQueryNormalizer.isValidISBN13("9782070408505"))
    }

    // MARK: Title cleaning — URLs and share-intro phrases

    @Test func stripsEmbeddedURL() {
        #expect(CatalogQueryNormalizer.cleanedTitle("Dune https://www.amazon.fr/dp/2266320294") == "Dune")
    }

    @Test func stripsShareIntroPhraseFrench() {
        #expect(CatalogQueryNormalizer.cleanedTitle("Regarde ce livre : Dune") == "Dune")
    }

    @Test func stripsShareIntroPhraseEnglish() {
        #expect(CatalogQueryNormalizer.cleanedTitle("Check out this book: Dune") == "Dune")
    }

    @Test func stripsAcheterPrefix() {
        #expect(CatalogQueryNormalizer.cleanedTitle("Achetez Dune") == "Dune")
    }

    // MARK: Title cleaning — retailer noise

    @Test func stripsLeadingRetailerPrefix() {
        #expect(CatalogQueryNormalizer.cleanedTitle("Amazon.fr : Dune") == "Dune")
    }

    @Test func stripsTrailingRetailerSuffixWithDash() {
        #expect(CatalogQueryNormalizer.cleanedTitle("Dune - Fnac") == "Dune")
    }

    @Test func stripsTrailingRetailerSuffixWithPipe() {
        #expect(CatalogQueryNormalizer.cleanedTitle("Dune | Babelio") == "Dune")
    }

    @Test func stripsSurRetailerSuffix() {
        #expect(CatalogQueryNormalizer.cleanedTitle("Dune sur Amazon") == "Dune")
    }

    @Test func stripsBedethequeStyleCategorySuffix() {
        #expect(CatalogQueryNormalizer.cleanedTitle("Dune - BD, informations, cotes") == "Dune")
    }

    // MARK: Title cleaning — format noise

    @Test func stripsKindleFormatNoise() {
        #expect(CatalogQueryNormalizer.cleanedTitle("Dune - Format Kindle") == "Dune")
    }

    @Test func stripsFrenchEditionParenthetical() {
        #expect(CatalogQueryNormalizer.cleanedTitle("Dune (French Edition)") == "Dune")
    }

    @Test func stripsBrocheNoise() {
        #expect(CatalogQueryNormalizer.cleanedTitle("Dune - Broché") == "Dune")
    }

    // MARK: Title cleaning — whitespace/punctuation cleanup

    @Test func collapsesInternalWhitespace() {
        #expect(CatalogQueryNormalizer.cleanedTitle("Dune   -   l'intégrale") == "Dune - l'intégrale")
    }

    @Test func trimsLeadingAndTrailingPunctuation() {
        #expect(CatalogQueryNormalizer.cleanedTitle(" : Dune - ") == "Dune")
    }

    @Test func leavesAnOrdinaryTitleUntouched() {
        #expect(CatalogQueryNormalizer.cleanedTitle("Dune") == "Dune")
    }

    @Test func handlesEmptyInputWithoutCrashing() {
        #expect(CatalogQueryNormalizer.cleanedTitle("") == "")
    }

    // MARK: Tokenization

    @Test func tokensFoldsDiacriticsAndCase() {
        let tokens = CatalogQueryNormalizer.tokens("Éléphant ÉTOILE")
        #expect(tokens.contains("elephant"))
        #expect(tokens.contains("etoile"))
    }

    @Test func tokensDropStopwords() {
        let tokens = CatalogQueryNormalizer.tokens("Le Petit Prince de Saint-Exupéry")
        #expect(!tokens.contains("le"))
        #expect(!tokens.contains("de"))
        #expect(tokens.contains("petit"))
        #expect(tokens.contains("prince"))
    }

    @Test func tokensOfEmptyStringIsEmpty() {
        #expect(CatalogQueryNormalizer.tokens("").isEmpty)
    }

    // MARK: Scoring

    @Test func scoreIsZeroWhenTitleTokensEmpty() {
        #expect(CatalogQueryNormalizer.score(shared: "Dune", title: "", authors: []) == 0)
    }

    @Test func scoreIsZeroWhenSharedTokensEmpty() {
        #expect(CatalogQueryNormalizer.score(shared: "", title: "Dune", authors: []) == 0)
    }

    @Test func scoreIsHighForExactTitleMatch() {
        let score = CatalogQueryNormalizer.score(shared: "Dune", title: "Dune", authors: [])
        // Full title coverage (1.0) + full Jaccard (0.5 * 1.0), no author bonus since none given.
        #expect(score == 1.5)
    }

    @Test func scoreGetsAuthorBonusWhenAuthorWordPresent() {
        let withoutAuthor = CatalogQueryNormalizer.score(shared: "Dune Frank Herbert", title: "Dune", authors: [])
        let withAuthor = CatalogQueryNormalizer.score(shared: "Dune Frank Herbert", title: "Dune", authors: ["Frank Herbert"])
        #expect(withAuthor > withoutAuthor)
        #expect(abs((withAuthor - withoutAuthor) - 0.3) < 0.0001)
    }

    @Test func scoreIsLowerForPartialTitleMatch() {
        let exact = CatalogQueryNormalizer.score(shared: "Dune", title: "Dune", authors: [])
        let partial = CatalogQueryNormalizer.score(shared: "Dune Messie", title: "Dune", authors: [])
        #expect(partial < exact)
    }

    @Test func scoreIsZeroForCompletelyUnrelatedText() {
        let score = CatalogQueryNormalizer.score(shared: "Le Comte de Monte-Cristo", title: "Dune", authors: ["Frank Herbert"])
        #expect(score == 0)
    }

    @Test func confidentScoreThresholdIsReachedByExactMatch() {
        let score = CatalogQueryNormalizer.score(shared: "Dune", title: "Dune", authors: [])
        #expect(score >= CatalogQueryNormalizer.confidentScore)
    }
}
