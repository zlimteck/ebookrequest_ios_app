import Foundation
import Observation

enum FileSortOption: String, CaseIterable, Identifiable {
    case nameAscending, nameDescending, sizeDescending, dateDescending, linkedFirst

    var id: String { rawValue }

    var label: String {
        switch self {
        case .nameAscending: return "Nom (A→Z)"
        case .nameDescending: return "Nom (Z→A)"
        case .sizeDescending: return "Taille (plus gros d'abord)"
        case .dateDescending: return "Date (plus récent d'abord)"
        case .linkedFirst: return "Liés à une demande d'abord"
        }
    }

    var symbolName: String {
        switch self {
        case .nameAscending: return "textformat.abc"
        case .nameDescending: return "textformat.abc"
        case .sizeDescending: return "arrow.down.right.and.arrow.up.left"
        case .dateDescending: return "clock"
        case .linkedFirst: return "link"
        }
    }
}

@MainActor
@Observable
final class FileManagerViewModel {
    var files: [AdminManagedFile] = []
    var isLoading = false
    var errorMessage: String?
    var actioningPath: String?
    var isUploading = false
    /// 0...1, only set while a file past the chunking threshold (80 MB) is going up in pieces.
    var uploadProgress: Double?
    var searchText = ""
    // Restored on init, saved on every change — same reasoning as the request/library filters.
    var sortOption: FileSortOption = .dateDescending {
        didSet { Self.persist(sortOption) }
    }

    /// Always over the full listing, not `visibleFiles` — a search/filter narrowing the list
    /// shouldn't make the summary look like the server has fewer files than it actually does.
    var totalCount: Int { files.count }
    var totalSize: Int { files.reduce(0) { $0 + $1.size } }

    var visibleFiles: [AdminManagedFile] {
        let filtered = searchText.isEmpty
            ? files
            : files.filter { $0.name.localizedCaseInsensitiveContains(searchText) }
        switch sortOption {
        case .nameAscending: return filtered.sorted { $0.name.localizedCompare($1.name) == .orderedAscending }
        case .nameDescending: return filtered.sorted { $0.name.localizedCompare($1.name) == .orderedDescending }
        case .sizeDescending: return filtered.sorted { $0.size > $1.size }
        case .dateDescending: return filtered.sorted { $0.modifiedAt > $1.modifiedAt }
        case .linkedFirst: return filtered.sorted { $0.linkedRequests.count > $1.linkedRequests.count }
        }
    }

    /// Set when a delete needs confirmation — drives the confirmation dialog/alert listing
    /// exactly which requests would revert to pending.
    var pendingDelete: (file: AdminManagedFile, linkedRequests: [LinkedRequestSummary])?
    /// Set when the rename text-field alert should be shown for this file.
    var renamingFile: AdminManagedFile?
    var renameText = ""

    /// Which backend actually holds these files (local disk, WebDAV, or S3) — shown as a badge
    /// next to the title so an admin doesn't mistake a WebDAV/S3-backed listing for the local
    /// disk. `nil` while unknown (still loading, or the request failed); defaults to not showing
    /// anything rather than guessing.
    var storageMode: BookStorageConfig.Mode?

    private let service: AdminService
    private let bookStorageService: BookStorageService
    private static let sortOptionDefaultsKey = "fileManager.sortOption"

    init(client: APIClient) {
        self.service = AdminService(client: client)
        self.bookStorageService = BookStorageService(client: client)
        self.sortOption = Self.restoredSortOption()
    }

    private static func restoredSortOption() -> FileSortOption {
        UserDefaults.standard.string(forKey: sortOptionDefaultsKey).flatMap(FileSortOption.init(rawValue:)) ?? .dateDescending
    }

    private static func persist(_ sortOption: FileSortOption) {
        UserDefaults.standard.set(sortOption.rawValue, forKey: sortOptionDefaultsKey)
    }

    func load() async {
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }
        async let mode = bookStorageService.config().fileStorageMode
        storageMode = try? await mode
        do {
            files = try await service.managedFiles()
        } catch let error as APIError {
            errorMessage = error.errorDescription
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func beginRename(_ file: AdminManagedFile) {
        renamingFile = file
        renameText = (file.name as NSString).deletingPathExtension
    }

    func confirmRename() async {
        guard let file = renamingFile else { return }
        let newName = renameText.trimmingCharacters(in: .whitespaces)
        renamingFile = nil
        guard !newName.isEmpty else { return }
        await act(on: file.filePath) {
            try await self.service.renameFile(name: file.name, newName: newName)
        }
    }

    /// First tap: if the file has no known linked requests, delete straight away. If it does
    /// (or the server disagrees with what we know), the delete call itself reports back what
    /// needs confirming.
    func requestDelete(_ file: AdminManagedFile) async {
        if !file.linkedRequests.isEmpty {
            pendingDelete = (file, file.linkedRequests)
            return
        }
        await performDelete(file, confirm: false)
    }

    func confirmPendingDelete() async {
        guard let pending = pendingDelete else { return }
        pendingDelete = nil
        await performDelete(pending.file, confirm: true)
    }

    private func performDelete(_ file: AdminManagedFile, confirm: Bool) async {
        actioningPath = file.filePath
        errorMessage = nil
        defer { actioningPath = nil }
        do {
            let outcome = try await service.deleteFile(name: file.name, confirm: confirm)
            switch outcome {
            case .requiresConfirmation(let linkedRequests):
                pendingDelete = (file, linkedRequests)
            case .deleted:
                await load()
            }
        } catch let error as APIError {
            errorMessage = error.errorDescription
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func upload(filename: String, mimeType: String, fileData: Data) async {
        isUploading = true
        uploadProgress = nil
        errorMessage = nil
        defer {
            isUploading = false
            uploadProgress = nil
        }
        do {
            try await service.uploadManagedFile(
                filename: filename, mimeType: mimeType, fileData: fileData,
                onProgress: { [weak self] progress in
                    Task { @MainActor in self?.uploadProgress = progress }
                }
            )
            await load()
        } catch let error as APIError {
            errorMessage = error.errorDescription
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func act(on filePath: String, _ operation: () async throws -> Void) async {
        actioningPath = filePath
        errorMessage = nil
        defer { actioningPath = nil }
        do {
            try await operation()
            await load()
        } catch let error as APIError {
            errorMessage = error.errorDescription
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
