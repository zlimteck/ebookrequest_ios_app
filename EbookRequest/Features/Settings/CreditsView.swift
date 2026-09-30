import SwiftUI

/// One open-source library used by the app, with its license type and repo link — link text is
/// the repo URL itself (kept short/legible) rather than a generic "Voir sur GitHub" label.
private struct CreditEntry: Identifiable {
    let name: String
    let license: String
    let url: URL
    /// Only set for a library that isn't a direct dependency — pulled in by Readium itself.
    let pulledInBy: String?

    var id: String { name }

    init(_ name: String, license: String, url: String, pulledInBy: String? = nil) {
        self.name = name
        self.license = license
        self.url = URL(string: url)!
        self.pulledInBy = pulledInBy
    }
}

/// Every third-party open-source library this app links against — required by most of their
/// licenses (MIT/BSD/Apache-2.0/Zlib all condition redistribution on keeping the copyright
/// notice reachable) and just good practice regardless. Verified against each repo's own
/// `LICENSE` file directly, not guessed — see the credits sweep that added this screen.
private let credits: [CreditEntry] = [
    CreditEntry("Readium Swift Toolkit", license: "BSD-3-Clause", url: "https://github.com/readium/swift-toolkit"),
    CreditEntry("CryptoSwift", license: "Zlib", url: "https://github.com/krzyzanowskim/CryptoSwift", pulledInBy: "Readium"),
    CreditEntry("Fuzi", license: "MIT", url: "https://github.com/readium/Fuzi", pulledInBy: "Readium"),
    CreditEntry("GCDWebServer", license: "BSD-3-Clause", url: "https://github.com/readium/GCDWebServer", pulledInBy: "Readium"),
    CreditEntry("ZIPFoundation", license: "MIT", url: "https://github.com/readium/ZIPFoundation", pulledInBy: "Readium"),
    CreditEntry("SwiftSoup", license: "MIT", url: "https://github.com/scinfu/SwiftSoup", pulledInBy: "Readium"),
    CreditEntry("DifferenceKit", license: "Apache-2.0", url: "https://github.com/ra1028/DifferenceKit", pulledInBy: "Readium"),
    CreditEntry("Zip", license: "MIT", url: "https://github.com/marmelroy/Zip", pulledInBy: "Readium"),
    CreditEntry("SQLite.swift", license: "MIT", url: "https://github.com/stephencelis/SQLite.swift", pulledInBy: "Readium"),
]

struct CreditsView: View {
    var body: some View {
        ZStack {
            DashboardBackground()

            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text("EbookRequest s'appuie sur les bibliothèques open source suivantes. Merci à leurs auteurs et contributeurs.")
                        .font(.footnote)
                        .foregroundStyle(AppTheme.textSecondary)

                    VStack(alignment: .leading, spacing: 0) {
                        ForEach(Array(credits.enumerated()), id: \.element.id) { index, entry in
                            creditRow(entry)
                            if index < credits.count - 1 {
                                Divider().overlay(AppTheme.cardBorder)
                            }
                        }
                    }
                    .dashboardCard()
                }
                .padding(20)
            }
        }
        .navigationTitle("Crédits")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func creditRow(_ entry: CreditEntry) -> some View {
        Link(destination: entry.url) {
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(entry.name)
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(AppTheme.textPrimary)
                    Spacer()
                    Text(entry.license)
                        .font(.caption2.weight(.medium))
                        .foregroundStyle(AppTheme.textSecondary)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(AppTheme.pillFill, in: .capsule)
                }
                if let pulledInBy = entry.pulledInBy {
                    Text("Utilisé via \(pulledInBy)")
                        .font(.caption2)
                        .foregroundStyle(AppTheme.textTertiary)
                }
            }
            .padding(.vertical, 10)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
