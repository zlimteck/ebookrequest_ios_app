import Foundation
import Observation

@MainActor
@Observable
final class PersonalDataViewModel {
    var exportedFileURL: URL?
    var isExporting = false
    var isDeleting = false
    var errorMessage: String?

    private let exportService: DataExportService
    private let userService: UserService

    init(client: APIClient) {
        self.exportService = DataExportService(client: client)
        self.userService = UserService(client: client)
    }

    func export(_ kind: DataExportService.Kind) async {
        isExporting = true
        exportedFileURL = nil
        errorMessage = nil
        defer { isExporting = false }
        do {
            exportedFileURL = try await exportService.export(kind)
        } catch let error as APIError {
            errorMessage = error.errorDescription
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    /// Returns `true` once the account is gone server-side — the caller then signs out locally.
    func deleteAccount(confirmation: String) async -> Bool {
        isDeleting = true
        errorMessage = nil
        defer { isDeleting = false }
        do {
            try await userService.deleteAccount(confirmation: confirmation)
            return true
        } catch let error as APIError {
            errorMessage = error.errorDescription
            return false
        } catch {
            errorMessage = error.localizedDescription
            return false
        }
    }
}
