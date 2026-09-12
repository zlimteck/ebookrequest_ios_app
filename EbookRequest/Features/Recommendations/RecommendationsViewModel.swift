import Foundation
import Observation

@MainActor
@Observable
final class RecommendationsViewModel {
    var recommendations: [BookRecommendation] = []
    var isLoading = false
    var isRegenerating = false
    var errorMessage: String?
    var infoMessage: String?
    var aiEnabled = true
    var generatedAt: Date?
    var regenerationsUsed = 0
    var regenerationsMax = 3
    var regenerationsRemaining = 3
    var windowResetAt: Date?
    private var hasLoaded = false

    private let service: RecommendationsService

    init(client: APIClient) {
        self.service = RecommendationsService(client: client)
    }

    var canRegenerate: Bool { regenerationsRemaining > 0 && !isRegenerating }

    func loadIfNeeded() async {
        guard !hasLoaded else { return }
        await load()
    }

    func load() async {
        isLoading = true
        errorMessage = nil
        defer {
            isLoading = false
            hasLoaded = true
        }
        do {
            apply(try await service.fetch())
        } catch let error as APIError {
            errorMessage = error.errorDescription
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func regenerate() async {
        guard canRegenerate else { return }
        isRegenerating = true
        errorMessage = nil
        defer { isRegenerating = false }
        do {
            apply(try await service.regenerate())
        } catch let error as APIError {
            errorMessage = error.errorDescription
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func apply(_ response: RecommendationsResponse) {
        aiEnabled = response.aiEnabled ?? true
        recommendations = response.recommendations
        infoMessage = (response.message?.isEmpty == false) ? response.message : nil
        generatedAt = response.generatedAt
        if let used = response.regenerationsUsed { regenerationsUsed = used }
        if let max = response.regenerationsMax { regenerationsMax = max }
        if let remaining = response.regenerationsRemaining { regenerationsRemaining = remaining }
        if let resetAt = response.windowResetAt { windowResetAt = resetAt }
    }
}
