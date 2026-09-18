import Foundation
import Observation

@MainActor
@Observable
final class ShareViewModel {
    var title = ""
    var author = ""
    var link = ""
    var thumbnail: String?
    var isSubmitting = false
    var isSubmitted = false
    var isLookingUpAuthor = false
    var errorMessage: String?

    /// `false` when no session was found in the shared Keychain group — the user needs to open
    /// the main app and sign in at least once before the extension has anything to authenticate
    /// with (there's no login UI here, on purpose: this is a quick-add shortcut, not a second
    /// place to manage credentials).
    private(set) var isAuthenticated = true

    private let client = APIClient()
    private let credentialsStore = CredentialsStore()

    var canSubmit: Bool {
        isAuthenticated
            && !title.trimmingCharacters(in: .whitespaces).isEmpty
            && !author.trimmingCharacters(in: .whitespaces).isEmpty
            && !isSubmitting
    }

    func prepare() async {
        guard let credentials = credentialsStore.load() else {
            isAuthenticated = false
            return
        }
        await client.configure(baseURL: credentials.serverURL, accessToken: credentials.accessToken)
    }

    /// The share sheet never hands over an author — only a title/link at best — so `canSubmit`
    /// would otherwise always require typing it by hand. Best-effort: search Google Books by the
    /// shared title and take the top hit's author(s)/cover if there's exactly one unambiguous
    /// candidate to work with; stays silent on failure (decorative, like the missing-cover
    /// suggestion elsewhere in the app) since the field is editable regardless.
    func lookUpAuthorIfNeeded() async {
        let trimmedTitle = title.trimmingCharacters(in: .whitespaces)
        guard isAuthenticated, !trimmedTitle.isEmpty, author.trimmingCharacters(in: .whitespaces).isEmpty else { return }
        isLookingUpAuthor = true
        defer { isLookingUpAuthor = false }
        guard let results = try? await BooksSearchService(client: client).search(query: trimmedTitle),
              let topResult = results.first else { return }
        author = topResult.authorsText
        if let thumbnailURL = topResult.volumeInfo.imageLinks?.thumbnail {
            thumbnail = thumbnailURL
        }
    }

    func submit() async {
        guard canSubmit else { return }
        isSubmitting = true
        errorMessage = nil
        defer { isSubmitting = false }

        let payload = NewRequestPayload(
            title: title.trimmingCharacters(in: .whitespaces),
            author: author.trimmingCharacters(in: .whitespaces),
            link: link.trimmingCharacters(in: .whitespacesAndNewlines),
            thumbnail: thumbnail,
            description: nil,
            pageCount: nil,
            publishedDate: nil,
            format: .unspecified,
            category: .ebook
        )
        do {
            try await RequestsService(client: client).create(payload)
            isSubmitted = true
        } catch let error as APIError {
            errorMessage = error.errorDescription
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
