import AppIntents
import Foundation

/// "Suis l'auteur Jack Ryan" — searches Open Library by name (same `AuthorsService.search`
/// `AuthorsView`'s own search sheet uses), confirms the best match with Siri (author identity
/// here is an Open Library key, not the name alone — see `AuthorsView`'s own doc comment on
/// why a confirmation matters for homonyms), then follows. `autoRequest` always starts `false`
/// here — turning it on is a deliberate per-author choice better made from the app itself
/// (`AuthorsView`'s own toggle), not blindly set by a voice command.
struct FollowAuthorIntent: AppIntent {
    static let title: LocalizedStringResource = "Suivre un auteur"
    static let openAppWhenRun: Bool = false

    @Parameter(title: "Auteur")
    var authorName: String

    static var parameterSummary: some ParameterSummary {
        Summary("Suivre \(\.$authorName)")
    }

    func perform() async throws -> some IntentResult & ProvidesDialog {
        guard let client = await IntentAuth.client() else {
            return .result(dialog: "Aucun compte EbookRequest connecté sur cet appareil.")
        }
        let service = AuthorsService(client: client)

        do {
            guard try await service.config().enabled else {
                return .result(dialog: "Le suivi d'auteurs est désactivé sur ce serveur.")
            }
        } catch {
            return .result(dialog: "Impossible de vérifier la disponibilité du suivi d'auteurs.")
        }

        let match: AuthorSearchResult
        do {
            guard let best = try await service.search(authorName).first else {
                return .result(dialog: "Aucun auteur trouvé pour « \(authorName) ».")
            }
            match = best
        } catch let error as APIError {
            return .result(dialog: IntentDialog(stringLiteral: error.errorDescription ?? "Échec de la recherche."))
        } catch {
            return .result(dialog: "Échec de la recherche.")
        }

        do {
            try await requestConfirmation(
                dialog: IntentDialog(stringLiteral: "Suivre \(match.name)\(match.topWork.isEmpty ? "" : " (\(match.topWork))") ?")
            )
        } catch {
            return .result(dialog: "D'accord, rien n'a été suivi.")
        }

        do {
            try await service.follow(match.openLibraryKey, autoRequest: false)
            return .result(dialog: "Vous suivez maintenant \(match.name).")
        } catch let error as APIError {
            return .result(dialog: IntentDialog(stringLiteral: error.errorDescription ?? "Échec du suivi."))
        } catch {
            return .result(dialog: "Échec du suivi.")
        }
    }
}
