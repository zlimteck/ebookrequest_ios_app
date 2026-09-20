import SwiftUI

enum LegalDocumentKind: String, Identifiable {
    case privacy
    case terms

    var id: String { rawValue }

    var title: String {
        switch self {
        case .privacy: return "Politique de confidentialité"
        case .terms: return "Conditions d'utilisation"
        }
    }

    var path: String { "/api/legal/\(rawValue)" }
}

/// Renders the server's Markdown legal documents (`GET /api/legal/privacy|terms`, `{content}`).
/// `Text` only handles inline Markdown, so headings/bullets are split out line by line.
struct LegalDocumentView: View {
    let kind: LegalDocumentKind
    @Environment(SessionManager.self) private var session
    @State private var lines: [String] = []
    @State private var isLoading = true
    @State private var errorMessage: String?

    private struct Response: Decodable { let content: String }

    var body: some View {
        ZStack {
            DashboardBackground()

            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    if isLoading {
                        ProgressView().tint(AppTheme.brand).frame(maxWidth: .infinity)
                    } else if let errorMessage {
                        Text(errorMessage).font(.footnote).foregroundStyle(AppTheme.statusRed)
                    } else {
                        ForEach(Array(lines.enumerated()), id: \.offset) { _, line in
                            lineView(line)
                        }
                    }
                }
                .padding(20)
            }
        }
        .navigationTitle(kind.title)
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
    }

    @ViewBuilder
    private func lineView(_ line: String) -> some View {
        let trimmed = line.trimmingCharacters(in: .whitespaces)
        if trimmed.isEmpty {
            EmptyView()
        } else if trimmed.hasPrefix("### ") {
            inline(String(trimmed.dropFirst(4))).font(.subheadline.weight(.semibold)).foregroundStyle(AppTheme.textPrimary).padding(.top, 6)
        } else if trimmed.hasPrefix("## ") {
            inline(String(trimmed.dropFirst(3))).font(.headline).foregroundStyle(AppTheme.textPrimary).padding(.top, 10)
        } else if trimmed.hasPrefix("# ") {
            inline(String(trimmed.dropFirst(2))).font(.title3.weight(.bold)).foregroundStyle(AppTheme.textPrimary)
        } else if trimmed.hasPrefix("- ") || trimmed.hasPrefix("* ") {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text("•").foregroundStyle(AppTheme.textTertiary)
                inline(String(trimmed.dropFirst(2))).foregroundStyle(AppTheme.textSecondary)
            }
            .font(.subheadline)
        } else {
            inline(trimmed).font(.subheadline).foregroundStyle(AppTheme.textSecondary)
        }
    }

    private func inline(_ markdown: String) -> Text {
        if let attributed = try? AttributedString(markdown: markdown) {
            return Text(attributed)
        }
        return Text(markdown)
    }

    private func load() async {
        do {
            let response: Response = try await session.apiClient.send(APIEndpoint(path: kind.path))
            lines = response.content.components(separatedBy: "\n")
        } catch APIError.decoding {
            // Older instances answer unknown `/api/*` routes with the web app's HTML page, not JSON.
            errorMessage = "Ce document n'est pas disponible sur ce serveur (mise à jour du serveur requise)."
        } catch let error as APIError {
            errorMessage = error.errorDescription
        } catch {
            errorMessage = error.localizedDescription
        }
        isLoading = false
    }
}
