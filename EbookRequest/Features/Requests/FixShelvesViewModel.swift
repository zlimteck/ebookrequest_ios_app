import Foundation
import Observation

/// Backs the "Corriger les étagères" sheet on an already-completed request — the
/// after-the-fact counterpart to the "Options avancées" shelf picker shown at request-creation
/// time. Always does a live check against Calibre-Web on open rather than trusting whatever was
/// selected when the request was created (the book may have been pushed to different shelves
/// since, manually or via a retry).
@MainActor
@Observable
final class FixShelvesViewModel {
    let requestId: String
    let isAdmin: Bool

    var calibreEnabled = false
    var ownShelves: [CalibreShelf] = []
    var selectedShelves: Set<String> = []
    var shelfTargetUsers: [CalibreShelfTargetUser] = []
    var extraShelfSelections: [String: Set<String>] = [:]

    var isLoading = false
    var isSaving = false
    var errorMessage: String?
    var resultMessage: String?

    private let calibreService: CalibreService
    private let requestsService: RequestsService

    init(requestId: String, isAdmin: Bool, client: APIClient) {
        self.requestId = requestId
        self.isAdmin = isAdmin
        self.calibreService = CalibreService(client: client)
        self.requestsService = RequestsService(client: client)
    }

    func load() async {
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }

        if let config = try? await calibreService.config() {
            calibreEnabled = config.enabled
            ownShelves = config.shelves
        }

        if isAdmin {
            shelfTargetUsers = (try? await requestsService.calibreShelfTargets()) ?? []
        }

        // `nil` means the server couldn't verify (book not yet confirmed in Calibre) — keep
        // the selection empty rather than claim a false negative.
        if let liveShelves = try? await calibreService.requestShelves(id: requestId) {
            selectedShelves = Set(liveShelves)
        }
    }

    func toggleOwnShelf(_ name: String) {
        if selectedShelves.contains(name) {
            selectedShelves.remove(name)
        } else {
            selectedShelves.insert(name)
        }
    }

    func toggleExtraShelf(userId: String, shelf: String) {
        var set = extraShelfSelections[userId] ?? []
        if set.contains(shelf) {
            set.remove(shelf)
        } else {
            set.insert(shelf)
        }
        extraShelfSelections[userId] = set
    }

    /// Keeps an earlier failure (own shelves) visible instead of overwriting it with a later one.
    private func appendError(_ message: String) {
        errorMessage = errorMessage.map { "\($0)\n\(message)" } ?? message
    }

    @discardableResult
    func save() async -> Bool {
        isSaving = true
        errorMessage = nil
        resultMessage = nil
        defer { isSaving = false }

        do {
            let result = try await calibreService.pushShelves(id: requestId, shelves: Array(selectedShelves))

            var parts: [String] = []
            if let succeeded = result.succeeded, !succeeded.isEmpty {
                parts.append("ajouté à \(succeeded.joined(separator: ", "))")
            }
            if let removed = result.removed, !removed.isEmpty {
                parts.append("retiré de \(removed.joined(separator: ", "))")
            }
            if let failed = result.failed, !failed.isEmpty {
                errorMessage = "Échec sur : \(failed.map(\.name).joined(separator: ", "))"
            } else {
                resultMessage = parts.isEmpty ? "Sélection d'étagères inchangée." : "Livre \(parts.joined(separator: ", "))."
            }

            if isAdmin {
                let targets = shelfTargetUsers.compactMap { user -> ExtraShelfTarget? in
                    let shelves = extraShelfSelections[user.id] ?? []
                    return shelves.isEmpty ? nil : ExtraShelfTarget(userId: user.id, shelves: Array(shelves))
                }
                if !targets.isEmpty {
                    // Was `try?` — a failed call (network, timeout, 5xx) vanished without a trace and
                    // the sheet then reported a clean save even though nothing reached the other
                    // accounts' shelves. Now surfaced like any per-user failure below.
                    do {
                        let extraResults = try await requestsService.pushExtraShelves(id: requestId, targets: targets)
                        let failedUsers = extraResults.filter { $0.status != "success" }
                        if !failedUsers.isEmpty {
                            appendError("Étagères additionnelles, problème pour : \(failedUsers.map(\.username).joined(separator: ", "))")
                        }
                    } catch let error as APIError {
                        appendError("Étagères additionnelles : \(error.errorDescription ?? "échec de l'envoi")")
                    } catch {
                        appendError("Étagères additionnelles : \(error.localizedDescription)")
                    }
                }
            }

            return errorMessage == nil
        } catch let error as APIError {
            errorMessage = error.errorDescription
            return false
        } catch {
            errorMessage = error.localizedDescription
            return false
        }
    }
}
