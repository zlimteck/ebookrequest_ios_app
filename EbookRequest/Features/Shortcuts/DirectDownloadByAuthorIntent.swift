import AppIntents
import Foundation

/// Valentine's "author" search mode is a browse feature, not a targeted lookup — it lists
/// every book by an author, with no title filter (Valentine's search only ever accepts
/// title *or* author *or* série, never combined). So unlike `DirectDownloadBookIntent`
/// (title search → single best match → confirm → download), this has an extra step: after
/// finding the author, it has to ask *which* of their books to download.
struct DirectDownloadByAuthorIntent: AppIntent {
    static let title: LocalizedStringResource = "Parcourir un auteur sur Valentine"
    static let openAppWhenRun: Bool = false

    @Parameter(title: "Auteur")
    var authorName: String

    static var parameterSummary: some ParameterSummary {
        Summary("Parcourir les livres de \(\.$authorName) sur Valentine")
    }

    func perform() async throws -> some IntentResult & ProvidesDialog {
        guard let credentials = CredentialsStore().load() else {
            return .result(dialog: "Aucun compte EbookRequest connecté sur cet appareil.")
        }
        let client = APIClient()
        await client.configure(baseURL: credentials.serverURL, accessToken: credentials.accessToken)
        let directSearchService = DirectSearchService(client: client)

        do {
            guard try await directSearchService.directSearchEnabled(),
                  try await directSearchService.valentineSourceEnabled() else {
                return .result(dialog: "La recherche directe Valentine est désactivée.")
            }
        } catch {
            return .result(dialog: "Impossible de vérifier la disponibilité de Valentine.")
        }

        let match: ValentineMatch
        do {
            guard let best = try await directSearchService.searchValentineMatches(authorName, mode: "author").first else {
                return .result(dialog: "Aucun auteur trouvé pour « \(authorName) » sur Valentine.")
            }
            match = best
        } catch let error as APIError {
            return .result(dialog: IntentDialog(stringLiteral: error.errorDescription ?? "Échec de la recherche."))
        } catch let error as DirectSearchUnavailableError {
            return .result(dialog: IntentDialog(stringLiteral: error.message))
        } catch {
            return .result(dialog: "Échec de la recherche.")
        }

        let books: [ValentineListingBook]
        do {
            books = try await directSearchService.valentineListingBooks(type: "author", url: match.url, name: match.name)
        } catch let error as APIError {
            return .result(dialog: IntentDialog(stringLiteral: error.errorDescription ?? "Échec du chargement des livres."))
        } catch {
            return .result(dialog: "Échec du chargement des livres.")
        }

        guard !books.isEmpty else {
            return .result(dialog: "Aucun livre trouvé pour « \(match.name) » sur Valentine.")
        }

        // AppIntents' multi-choice disambiguation isn't reachable as a plain function here
        // (the framework offers it only through parameter-level dynamic-options resolution,
        // not as an ad-hoc call inside `perform()`), so this walks the list one book at a
        // time instead — Siri asks "download this one?" per title, capped so a prolific
        // author doesn't turn into an endless back-and-forth.
        var chosen: ValentineListingBook?
        for book in books.prefix(5) {
            do {
                try await requestConfirmation(
                    dialog: IntentDialog(stringLiteral: "« \(book.title) »\(book.author.map { " de \($0)" } ?? ""). Lancer le téléchargement ?")
                )
                chosen = book
                break
            } catch {
                continue
            }
        }
        guard let chosen else {
            return .result(dialog: "Aucun livre sélectionné.")
        }

        do {
            let result = try await directSearchService.directDownload(
                source: .valentine(ebookId: chosen.id),
                title: chosen.title,
                author: chosen.author ?? match.name,
                category: .ebook
            )
            if result.success {
                return .result(dialog: "« \(chosen.title) » a été téléchargé avec succès.")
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
