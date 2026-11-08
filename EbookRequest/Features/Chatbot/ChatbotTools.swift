import Foundation
import FoundationModels

// Tools handed to Apple's models, mirroring the simple, safe subset of the server chatbot's
// tools (`chatbotService.js`). Each one calls the same REST routes the rest of the app uses,
// so quotas, duplicate rules and permissions stay enforced server-side. Book recommendations
// are deliberately NOT offered here: a language model without a real catalogue behind it will
// happily invent titles.

struct MyRequestsTool: Tool {
    let name = "get_my_requests"
    let description = "Liste les demandes de livres de l'utilisateur avec leur statut. À utiliser pour toute question sur ses demandes."
    let client: APIClient

    @Generable
    struct Arguments {
        @Guide(description: "Statut à afficher", .anyOf(["all", "pending", "completed", "canceled"]))
        var status: String
    }

    func call(arguments: Arguments) async throws -> String {
        let filter = RequestStatus(rawValue: arguments.status)
        let requests = try await RequestsService(client: client).myRequests(status: filter)
        guard !requests.isEmpty else { return "Aucune demande." }
        return requests.prefix(15).map { "\($0.title), \($0.author) : \($0.status.displayName)" }.joined(separator: "\n")
    }
}

struct MyStatsTool: Tool {
    let name = "get_my_stats"
    let description = "Donne les statistiques de l'utilisateur : nombre de demandes en attente, terminées, annulées et téléchargées."
    let client: APIClient

    @Generable
    struct Arguments {}

    func call(arguments: Arguments) async throws -> String {
        let stats = try await UserService(client: client).stats().stats
        return "Total \(stats.total), en attente \(stats.pending), terminées \(stats.completed), annulées \(stats.canceled), téléchargées \(stats.downloaded), taux de réussite \(stats.completionRate)%."
    }
}

struct MyLibraryTool: Tool {
    let name = "get_my_library"
    let description = "Liste les livres de la bibliothèque de lecture de l'utilisateur (lus ou non lus), avec leur identifiant pour update_reading_progress/remove_from_library."
    let client: APIClient

    @Generable
    struct Arguments {
        @Guide(description: "Statut de lecture", .anyOf(["all", "read", "unread"]))
        var status: String
    }

    func call(arguments: Arguments) async throws -> String {
        let entries = try await ReadingService(client: client).list(status: ReadingStatus(rawValue: arguments.status))
        guard !entries.isEmpty else { return "Aucun livre." }
        // `id` included (not shown to the user, just for the model's own book-keeping) — mirrors
        // the server's own chatbot tools, which added the Mongo id to this same tool's output
        // so update_reading_progress/remove_from_library can target an entry afterward.
        return entries.prefix(20).map { entry in
            let state = entry.status == .read ? "lu" : "non lu"
            return "[id:\(entry.id)] \(entry.title), \(entry.author) (\(state), progression \(entry.readingProgress)%)"
        }.joined(separator: "\n")
    }
}

struct UpdateReadingProgressTool: Tool {
    let name = "update_reading_progress"
    let description = "Met à jour la progression de lecture (0-100%) ou le statut (lu/non lu) d'un livre de la bibliothèque. Utilise d'abord get_my_library pour trouver son identifiant."
    let client: APIClient

    @Generable
    struct Arguments {
        @Guide(description: "Identifiant de l'entrée de bibliothèque, tel que renvoyé par get_my_library")
        var entryId: String
        @Guide(description: "Nouvelle progression de lecture, de 0 à 100")
        var progress: Int
    }

    func call(arguments: Arguments) async throws -> String {
        let clamped = max(0, min(100, arguments.progress))
        let entry = try await ReadingService(client: client).update(
            id: arguments.entryId, status: clamped >= 100 ? .read : nil, readingProgress: clamped
        )
        return "Progression de « \(entry.title) » mise à jour : \(entry.readingProgress)%\(entry.status == .read ? ", marqué comme lu" : "")."
    }
}

struct AddToLibraryTool: Tool {
    let name = "add_to_library"
    let description = "Ajoute un livre à la bibliothèque de lecture (pas une demande de téléchargement). À appeler après search_books et confirmation de l'utilisateur."
    let client: APIClient

    @Generable
    struct Arguments {
        @Guide(description: "Titre exact du livre, tel que renvoyé par search_books")
        var title: String
        @Guide(description: "Auteur du livre, tel que renvoyé par search_books")
        var author: String
    }

    func call(arguments: Arguments) async throws -> String {
        let match = try await BooksSearchService(client: client).search(query: "\(arguments.title) \(arguments.author)", author: arguments.author).first
        let thumbnail = match?.volumeInfo.imageLinks?.thumbnail
        let entry = try await ReadingService(client: client).add(
            title: arguments.title, author: arguments.author, thumbnail: thumbnail, googleBooksId: match?.id
        )
        return "« \(entry.title) » ajouté à la bibliothèque."
    }
}

struct RemoveFromLibraryTool: Tool {
    let name = "remove_from_library"
    let description = "Retire un livre de la bibliothèque de lecture. Utilise d'abord get_my_library pour trouver son identifiant, et attends une confirmation explicite de l'utilisateur avant d'appeler cet outil."
    let client: APIClient

    @Generable
    struct Arguments {
        @Guide(description: "Identifiant de l'entrée de bibliothèque, tel que renvoyé par get_my_library")
        var entryId: String
    }

    func call(arguments: Arguments) async throws -> String {
        try await ReadingService(client: client).delete(id: arguments.entryId)
        return "Livre retiré de la bibliothèque."
    }
}

struct SearchAuthorsTool: Tool {
    let name = "search_authors"
    let description = "Cherche un auteur par son nom, pour le suivre ensuite avec follow_author."
    let client: APIClient

    @Generable
    struct Arguments {
        @Guide(description: "Nom de l'auteur")
        var name: String
    }

    func call(arguments: Arguments) async throws -> String {
        let results = try await AuthorsService(client: client).search(arguments.name)
        guard !results.isEmpty else { return "Aucun auteur trouvé." }
        return results.prefix(5).map { "[clé:\($0.openLibraryKey)] \($0.name)\($0.topWork.isEmpty ? "" : " — \($0.topWork)")" }.joined(separator: "\n")
    }
}

struct FollowAuthorTool: Tool {
    let name = "follow_author"
    let description = "Suit un auteur pour être notifié de ses nouvelles sorties. À appeler après search_authors et confirmation de l'utilisateur, avec la clé Open Library exacte renvoyée."
    let client: APIClient

    @Generable
    struct Arguments {
        @Guide(description: "Clé Open Library de l'auteur, telle que renvoyée par search_authors (ex. OL23919A)")
        var openLibraryKey: String
    }

    func call(arguments: Arguments) async throws -> String {
        do {
            try await AuthorsService(client: client).follow(arguments.openLibraryKey, autoRequest: false)
            return "Auteur suivi."
        } catch let error as APIError {
            return "Échec du suivi : \(error.errorDescription ?? "erreur")."
        }
    }
}

struct UnfollowAuthorTool: Tool {
    let name = "unfollow_author"
    let description = "Ne plus suivre un auteur. Utilise get_my_followed_authors pour trouver sa clé Open Library."
    let client: APIClient

    @Generable
    struct Arguments {
        @Guide(description: "Clé Open Library de l'auteur à ne plus suivre")
        var openLibraryKey: String
    }

    func call(arguments: Arguments) async throws -> String {
        try await AuthorsService(client: client).unfollow(arguments.openLibraryKey)
        return "Auteur retiré du suivi."
    }
}

struct MyFollowedAuthorsTool: Tool {
    let name = "get_my_followed_authors"
    let description = "Liste les auteurs suivis par l'utilisateur, avec leur clé Open Library pour unfollow_author."
    let client: APIClient

    @Generable
    struct Arguments {}

    func call(arguments: Arguments) async throws -> String {
        let authors = try await AuthorsService(client: client).followedAuthors().authors
        guard !authors.isEmpty else { return "Aucun auteur suivi." }
        return authors.map { "[clé:\($0.openLibraryKey)] \($0.name)" }.joined(separator: "\n")
    }
}

struct UpcomingReleasesTool: Tool {
    let name = "get_upcoming_releases"
    let description = "Liste les prochaines sorties de livres à venir (BnF, Hardcover), tous auteurs confondus."
    let client: APIClient

    @Generable
    struct Arguments {
        @Guide(description: "Texte de recherche optionnel sur le titre ou l'auteur")
        var search: String
    }

    func call(arguments: Arguments) async throws -> String {
        let response = try await UpcomingReleasesService(client: client).list(search: arguments.search, limit: 10)
        guard !response.items.isEmpty else { return "Aucune sortie à venir pour le moment." }
        return response.items.map { "\($0.title), \($0.author) — \($0.releaseDate.formatted(date: .abbreviated, time: .omitted))" }.joined(separator: "\n")
    }
}

struct TrendingReleasesTool: Tool {
    let name = "get_trending_releases"
    let description = "Liste les livres tendance du mois, par catégorie."
    let client: APIClient

    @Generable
    struct Arguments {
        @Guide(description: "Catégorie", .anyOf(["all", "thriller", "romance", "sf", "bd", "fantasy", "literary"]))
        var category: String
    }

    func call(arguments: Arguments) async throws -> String {
        let books = try await TrendingService(client: client).monthly(category: TrendingCategory(rawValue: arguments.category) ?? .all)
        guard !books.isEmpty else { return "Aucune tendance disponible." }
        return books.prefix(10).map { "\($0.title), \($0.author)" }.joined(separator: "\n")
    }
}

struct ProwlarrSearchTool: Tool {
    let name = "prowlarr_search"
    let description = "Cherche un livre sur les indexeurs torrent/NZB via Prowlarr (lecture seule — ne lance aucun téléchargement, à utiliser seulement si l'utilisateur le demande explicitement)."
    let client: APIClient

    @Generable
    struct Arguments {
        @Guide(description: "Titre à rechercher")
        var query: String
    }

    func call(arguments: Arguments) async throws -> String {
        let results = try await DirectSearchService(client: client).searchProwlarr(arguments.query)
        guard !results.isEmpty else { return "Aucun résultat." }
        return results.prefix(5).map { result in
            let size = result.size.map { ByteCountFormatter.string(fromByteCount: Int64($0), countStyle: .file) }
            return "\(result.title)\(size.map { " (\($0))" } ?? "")"
        }.joined(separator: "\n")
    }
}

struct MyNotificationsTool: Tool {
    let name = "get_notifications"
    let description = "Liste les dernières notifications de l'utilisateur (demandes terminées, commentaires admin, etc.)."
    let client: APIClient

    @Generable
    struct Arguments {}

    func call(arguments: Arguments) async throws -> String {
        let items = try await NotificationsService(client: client).history()
        guard !items.isEmpty else { return "Aucune notification." }
        return items.prefix(10).map { "\($0.title)\($0.seen ? "" : " (non lue)")" }.joined(separator: "\n")
    }
}

struct MyProfileTool: Tool {
    let name = "get_my_profile"
    let description = "Donne le profil de l'utilisateur : pseudo, email, date d'inscription."
    let client: APIClient

    @Generable
    struct Arguments {}

    func call(arguments: Arguments) async throws -> String {
        let user = try await UserService(client: client).me()
        var parts = ["Pseudo : \(user.username)"]
        if let email = user.email, !email.isEmpty { parts.append("Email : \(email)") }
        if let createdAt = user.createdAt { parts.append("Membre depuis : \(createdAt.formatted(date: .abbreviated, time: .omitted))") }
        return parts.joined(separator: "\n")
    }
}

struct MyAchievementsTool: Tool {
    let name = "get_my_achievements"
    let description = "Donne les succès déjà débloqués par l'utilisateur et sa série d'activité."
    let client: APIClient

    @Generable
    struct Arguments {}

    func call(arguments: Arguments) async throws -> String {
        let response = try await UserService(client: client).achievements()
        var parts = ["\(response.summary.unlocked) / \(response.summary.total) succès débloqués."]
        if let streak = response.streak, streak.current > 0 {
            parts.append("Série d'activité actuelle : \(streak.current) jour(s) (record \(streak.longest)).")
        }
        return parts.joined(separator: "\n")
    }
}

struct SearchBooksTool: Tool {
    let name = "search_books"
    let description = "Cherche des livres dans le catalogue (titre, éventuellement avec l'auteur). Seule source fiable pour citer un livre : ne jamais en citer un qui n'est pas dans ces résultats."
    let client: APIClient

    @Generable
    struct Arguments {
        @Guide(description: "Titre du livre, éventuellement suivi de l'auteur")
        var query: String
    }

    func call(arguments: Arguments) async throws -> String {
        let results = try await BooksSearchService(client: client).search(query: arguments.query)
        guard !results.isEmpty else { return "Aucun résultat." }
        return results.prefix(5).map { result in
            let year = result.volumeInfo.publishedDate?.prefix(4).description ?? ""
            return "\(result.volumeInfo.title) de \(result.authorsText)\(year.isEmpty ? "" : " (\(year))")"
        }.joined(separator: "\n")
    }
}

struct SubmitRequestTool: Tool {
    let name = "submit_request"
    let description = "Crée une demande pour un livre. À appeler UNIQUEMENT après avoir cherché le livre avec search_books et après que l'utilisateur a explicitement confirmé qu'il veut le demander."
    let client: APIClient

    @Generable
    struct Arguments {
        @Guide(description: "Titre exact du livre, tel que renvoyé par search_books")
        var title: String
        @Guide(description: "Auteur du livre, tel que renvoyé par search_books")
        var author: String
    }

    func call(arguments: Arguments) async throws -> String {
        let requests = RequestsService(client: client)
        let query = "\(arguments.title) \(arguments.author)"
        guard let match = try await BooksSearchService(client: client).search(query: query, author: arguments.author).first else {
            return "Livre introuvable dans le catalogue, demande non créée."
        }
        let info = match.volumeInfo
        if try await requests.checkDuplicate(title: info.title, author: match.authorsText).duplicate {
            return "Une demande existe déjà pour ce livre, rien n'a été créé."
        }
        let payload = NewRequestPayload(
            title: info.title,
            author: match.authorsText,
            link: info.previewLink ?? info.infoLink ?? "",
            thumbnail: info.imageLinks?.thumbnail,
            description: info.description,
            pageCount: info.pageCount,
            publishedDate: info.publishedDate,
            format: .unspecified,
            category: .ebook
        )
        do {
            try await requests.create(payload)
            return "Demande créée pour \(info.title) de \(match.authorsText)."
        } catch let error as APIError {
            return "Demande refusée : \(error.errorDescription ?? "erreur")."
        }
    }
}
