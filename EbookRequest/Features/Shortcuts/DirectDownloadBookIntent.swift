import AppIntents
import Foundation

/// Unlike `CreateBookRequestIntent` (plain Google-Books-less request, no source-specific
/// search), this bypasses Google Books entirely and searches Valentine/Fourtoutici directly
/// — same "recherche directe" feature as `NewRequestView`'s source picker, just voice-driven.
///
/// A title search can return several loosely-matching results (unlike Google Books' fairly
/// precise `intitle:`/`inauthor:` queries), and this *downloads immediately* on confirmation
/// — a real, irreversible side effect — so the best/first match is spoken back via
/// `requestConfirmation` before anything happens, rather than silently acting on it. This
/// mirrors the confirmation dialog `NewRequestView` shows for the same action in-app.
enum DirectDownloadSourceOption: String, AppEnum {
    case valentine
    case fourtoutici

    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Source"
    static let caseDisplayRepresentations: [DirectDownloadSourceOption: DisplayRepresentation] = [
        .valentine: "Valentine",
        .fourtoutici: "Fourtoutici",
    ]

    var displayName: String {
        self == .valentine ? "Valentine" : "Fourtoutici"
    }
}

struct DirectDownloadBookIntent: AppIntent {
    static let title: LocalizedStringResource = "Recherche directe de livre"
    static let openAppWhenRun: Bool = false

    @Parameter(title: "Source")
    var source: DirectDownloadSourceOption

    @Parameter(title: "Titre")
    var bookTitle: String

    static var parameterSummary: some ParameterSummary {
        Summary("Rechercher \(\.$bookTitle) sur \(\.$source)")
    }

    func perform() async throws -> some IntentResult & ProvidesDialog {
        guard let credentials = CredentialsStore().load() else {
            return .result(dialog: "Aucun compte EbookRequest connecté sur cet appareil.")
        }
        let client = APIClient()
        await client.configure(baseURL: credentials.serverURL, accessToken: credentials.accessToken)
        let directSearchService = DirectSearchService(client: client)

        do {
            guard try await directSearchService.directSearchEnabled() else {
                return .result(dialog: "La recherche directe a été désactivée par un administrateur.")
            }
            let sourceEnabled = source == .valentine
                ? try await directSearchService.valentineSourceEnabled()
                : try await directSearchService.fourtouticiSourceEnabled()
            guard sourceEnabled else {
                return .result(dialog: "\(source.displayName) est désactivé côté serveur.")
            }
        } catch {
            return .result(dialog: "Impossible de vérifier la disponibilité de cette source.")
        }

        let title: String
        let author: String
        let downloadSource: DirectDownloadSource

        do {
            switch source {
            case .valentine:
                guard let best = try await directSearchService.searchValentineTitles(bookTitle).first else {
                    return .result(dialog: "Aucun résultat trouvé pour « \(bookTitle) » sur Valentine.")
                }
                title = best.title
                author = best.author ?? "Auteur inconnu"
                downloadSource = .valentine(ebookId: best.id)
            case .fourtoutici:
                guard let best = try await directSearchService.searchFourtoutici(bookTitle).first else {
                    return .result(dialog: "Aucun résultat trouvé pour « \(bookTitle) » sur Fourtoutici.")
                }
                title = best.title
                author = best.author ?? "Auteur inconnu"
                downloadSource = .fourtoutici(fileId: best.id)
            }
        } catch let error as APIError {
            return .result(dialog: IntentDialog(stringLiteral: error.errorDescription ?? "Échec de la recherche."))
        } catch let error as DirectSearchUnavailableError {
            return .result(dialog: IntentDialog(stringLiteral: error.message))
        } catch {
            return .result(dialog: "Échec de la recherche.")
        }

        do {
            try await requestConfirmation(
                dialog: "J'ai trouvé « \(title) » de \(author) sur \(source.displayName). Lancer le téléchargement ?"
            )
        } catch {
            return .result(dialog: "Téléchargement annulé.")
        }

        do {
            let result = try await directSearchService.directDownload(source: downloadSource, title: title, author: author, category: .ebook)
            if result.success {
                return .result(dialog: "« \(title) » a été téléchargé avec succès.")
            } else {
                return .result(dialog: IntentDialog(stringLiteral: result.error ?? "La demande a été créée mais le téléchargement a échoué."))
            }
        } catch let error as APIError {
            return .result(dialog: IntentDialog(stringLiteral: error.errorDescription ?? "Échec du téléchargement."))
        } catch {
            return .result(dialog: "Échec du téléchargement.")
        }
    }
}
