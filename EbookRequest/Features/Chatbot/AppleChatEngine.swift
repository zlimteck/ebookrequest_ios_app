import Foundation
import FoundationModels

/// Conversation backed by Apple's language models instead of the server's AI provider.
/// `privateCloud` (iOS 27+) is the larger model running in Apple's Private Cloud Compute,
/// `onDevice` the small one built into the device; both take the same tools, which call the
/// app's own REST routes.
enum AppleChatModelKind: String, CaseIterable, Sendable {
    case privateCloud
    case onDevice

    var displayName: String {
        switch self {
        case .privateCloud: return "Apple (cloud privé)"
        case .onDevice: return "Apple (sur l'appareil)"
        }
    }

    var isAvailable: Bool {
        switch self {
        case .privateCloud:
            // Private Cloud Compute needs Apple's managed entitlement
            // `com.apple.developer.private-cloud-compute` (request form on developer.apple.com).
            // Without it FoundationModels doesn't throw, it crashes with a fatal error, so the
            // code is compiled out until the entitlement is granted and the
            // `PRIVATE_CLOUD_COMPUTE` compilation condition is set (see `project.yml`).
            #if PRIVATE_CLOUD_COMPUTE
            if #available(iOS 27.0, *) {
                return PrivateCloudComputeLanguageModel().isAvailable
            }
            #endif
            return false
        case .onDevice:
            return SystemLanguageModel.default.availability == .available
        }
    }
}

@MainActor
final class AppleChatEngine {
    private let kind: AppleChatModelKind
    private let client: APIClient
    private var session: LanguageModelSession?

    init(kind: AppleChatModelKind, client: APIClient) {
        self.kind = kind
        self.client = client
    }

    private static let instructions = """
    Tu es l'assistant de l'application EbookRequest, qui sert à demander des livres numériques et à suivre sa bibliothèque.
    Réponds en français, de façon courte et claire.
    Pour toute information sur les demandes, la bibliothèque, les auteurs suivis, les notifications, le profil, les succès ou les statistiques de l'utilisateur, utilise les outils : ne devine jamais.
    Ne cite jamais un livre qui ne vient pas des résultats de search_books, get_upcoming_releases, get_trending_releases ou prowlarr_search : n'invente aucun titre ni auteur.
    Avant de créer une demande, cherche le livre, propose le résultat trouvé et attends que l'utilisateur confirme clairement avant d'appeler submit_request. Même règle pour add_to_library, remove_from_library, follow_author et unfollow_author : toujours chercher/lister puis attendre une confirmation explicite avant d'agir.
    N'utilise prowlarr_search que si l'utilisateur le demande explicitement : ça ne lance aucun téléchargement, c'est juste une recherche.
    Tu ne fais pas de recommandations de lecture personnalisées (pas d'IA générative pour ça) : dis simplement que tu ne peux pas et propose de chercher un livre précis, une tendance (get_trending_releases) ou une prochaine sortie (get_upcoming_releases) à la place.
    """

    private func makeSession() -> LanguageModelSession {
        let tools: [any Tool] = [
            MyRequestsTool(client: client), MyStatsTool(client: client), MyLibraryTool(client: client),
            SearchBooksTool(client: client), SubmitRequestTool(client: client),
            UpdateReadingProgressTool(client: client), AddToLibraryTool(client: client), RemoveFromLibraryTool(client: client),
            SearchAuthorsTool(client: client), FollowAuthorTool(client: client), UnfollowAuthorTool(client: client),
            MyFollowedAuthorsTool(client: client), UpcomingReleasesTool(client: client), TrendingReleasesTool(client: client),
            ProwlarrSearchTool(client: client), MyNotificationsTool(client: client), MyProfileTool(client: client),
            MyAchievementsTool(client: client),
        ]
        #if PRIVATE_CLOUD_COMPUTE
        if kind == .privateCloud, #available(iOS 27.0, *) {
            return LanguageModelSession(model: PrivateCloudComputeLanguageModel(), tools: tools, instructions: Self.instructions)
        }
        #endif
        return LanguageModelSession(model: SystemLanguageModel.default, tools: tools, instructions: Self.instructions)
    }

    /// Streams the reply: `onPartial` receives the full text so far each time it grows. Returns
    /// the final text.
    func respond(to text: String, onPartial: @MainActor (String) -> Void) async throws -> String {
        let session = session ?? makeSession()
        self.session = session
        do {
            var latest = ""
            for try await snapshot in session.streamResponse(to: text) {
                latest = snapshot.content
                onPartial(latest)
            }
            return latest
        } catch {
            // A session that hit a limit (context window, guardrails) is unusable afterwards.
            self.session = nil
            throw error
        }
    }

    func reset() {
        session = nil
    }
}
