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
    let description = "Liste les livres de la bibliothèque de lecture de l'utilisateur (lus ou non lus)."
    let client: APIClient

    @Generable
    struct Arguments {
        @Guide(description: "Statut de lecture", .anyOf(["all", "read", "unread"]))
        var status: String
    }

    func call(arguments: Arguments) async throws -> String {
        let entries = try await ReadingService(client: client).list(status: ReadingStatus(rawValue: arguments.status))
        guard !entries.isEmpty else { return "Aucun livre." }
        return entries.prefix(20).map { entry in
            let state = entry.status == .read ? "lu" : "non lu"
            return "\(entry.title), \(entry.author) (\(state))"
        }.joined(separator: "\n")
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
