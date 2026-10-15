import SwiftUI
import UniformTypeIdentifiers

struct FileManagerView: View {
    @Environment(SessionManager.self) private var session
    @State private var viewModel: FileManagerViewModel?
    @State private var isPresentingFileImporter = false

    var body: some View {
        ZStack {
            DashboardBackground()

            Group {
                if let viewModel {
                    content(viewModel)
                } else {
                    ProgressView().tint(AppTheme.brand)
                }
            }
        }
        .navigationTitle("Gestionnaire de fichiers")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if let mode = viewModel?.storageMode, mode != .local {
                ToolbarItem(placement: .principal) {
                    VStack(spacing: 2) {
                        Text("Gestionnaire de fichiers")
                            .font(.headline)
                            .foregroundStyle(AppTheme.textPrimary)
                        storageModeBadge(mode)
                    }
                }
            }
            ToolbarItem(placement: .primaryAction) {
                Menu {
                    Picker("Trier par", selection: sortBinding) {
                        ForEach(FileSortOption.allCases) { option in
                            Label(option.label, systemImage: option.symbolName).tag(option)
                        }
                    }
                } label: {
                    Label("Trier", systemImage: "arrow.up.arrow.down.circle")
                        .labelStyle(.iconOnly)
                        .font(.system(size: 17, weight: .semibold))
                }
            }
            ToolbarItem(placement: .primaryAction) {
                Button {
                    isPresentingFileImporter = true
                } label: {
                    if viewModel?.isUploading == true {
                        if let progress = viewModel?.uploadProgress {
                            Text("\(Int(progress * 100)) %")
                                .font(.caption.weight(.semibold))
                                .monospacedDigit()
                        } else {
                            ProgressView()
                        }
                    } else {
                        Label("Envoyer un fichier", systemImage: "plus")
                            .labelStyle(.iconOnly)
                            .font(.system(size: 17, weight: .semibold))
                    }
                }
                .disabled(viewModel?.isUploading == true)
            }
        }
        .fileImporter(isPresented: $isPresentingFileImporter, allowedContentTypes: [.data], allowsMultipleSelection: false) { result in
            guard case .success(let urls) = result, let url = urls.first else { return }
            handlePickedFile(url)
        }
        .task {
            if viewModel == nil {
                viewModel = FileManagerViewModel(client: session.apiClient)
            }
            await viewModel?.load()
        }
        .alert("Renommer", isPresented: renameAlertBinding, presenting: viewModel) { viewModel in
            TextField("Nouveau nom", text: Binding(get: { viewModel.renameText }, set: { viewModel.renameText = $0 }))
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
            Button("Annuler", role: .cancel) { viewModel.renamingFile = nil }
            Button("Renommer") { Task { await viewModel.confirmRename() } }
        }
        .confirmationDialog(
            "Fichier lié à des demandes",
            isPresented: deleteConfirmationBinding,
            presenting: viewModel?.pendingDelete
        ) { pending in
            Button("Supprimer et repasser \(pending.linkedRequests.count) demande(s) en attente", role: .destructive) {
                Task { await viewModel?.confirmPendingDelete() }
            }
            Button("Annuler", role: .cancel) { viewModel?.pendingDelete = nil }
        } message: { pending in
            Text(pending.linkedRequests.map { "\($0.title)\nRequête effectuée par : \($0.username)" }.joined(separator: "\n\n"))
        }
    }

    @ViewBuilder
    private func content(_ viewModel: FileManagerViewModel) -> some View {
        @Bindable var viewModel = viewModel

        List {
            if viewModel.totalCount > 0 {
                summaryRow(viewModel)
                    .listRowSeparator(.hidden)
                    .listRowBackground(Color.clear)
            }

            if let errorMessage = viewModel.errorMessage {
                Label(errorMessage, systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(AppTheme.statusRed)
                    .listRowSeparator(.hidden)
                    .listRowBackground(Color.clear)
            }

            if viewModel.visibleFiles.isEmpty && !viewModel.isLoading {
                Text(viewModel.searchText.isEmpty ? "Aucun fichier." : "Aucun résultat.")
                    .font(.caption)
                    .foregroundStyle(AppTheme.textTertiary)
                    .listRowSeparator(.hidden)
                    .listRowBackground(Color.clear)
            }

            ForEach(viewModel.visibleFiles) { file in
                fileRow(file, viewModel)
                    .dashboardCard(cornerRadius: 16, padding: 12)
                    .listRowSeparator(.hidden)
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets(top: 4, leading: 20, bottom: 4, trailing: 20))
                    .swipeActions(edge: .trailing) {
                        Button(role: .destructive) {
                            Task { await viewModel.requestDelete(file) }
                        } label: {
                            Label("Supprimer", systemImage: "trash")
                        }
                        .tint(AppTheme.statusRed)
                    }
                    .swipeActions(edge: .leading) {
                        Button {
                            viewModel.beginRename(file)
                        } label: {
                            Label("Renommer", systemImage: "pencil")
                        }
                        .tint(AppTheme.brand)
                    }
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .searchable(text: $viewModel.searchText, placement: .navigationBarDrawer(displayMode: .always), prompt: "Rechercher un fichier")
        .refreshable { await viewModel.load() }
    }

    private var sortBinding: Binding<FileSortOption> {
        Binding(get: { viewModel?.sortOption ?? .dateDescending }, set: { viewModel?.sortOption = $0 })
    }

    private var renameAlertBinding: Binding<Bool> {
        Binding(get: { viewModel?.renamingFile != nil }, set: { if !$0 { viewModel?.renamingFile = nil } })
    }

    private var deleteConfirmationBinding: Binding<Bool> {
        Binding(get: { viewModel?.pendingDelete != nil }, set: { if !$0 { viewModel?.pendingDelete = nil } })
    }

    private func handlePickedFile(_ url: URL) {
        guard url.startAccessingSecurityScopedResource() else { return }
        defer { url.stopAccessingSecurityScopedResource() }
        guard let data = try? Data(contentsOf: url) else { return }
        let mimeType = UTType(filenameExtension: url.pathExtension)?.preferredMIMEType ?? "application/octet-stream"
        Task { await viewModel?.upload(filename: url.lastPathComponent, mimeType: mimeType, fileData: data) }
    }

    private func summaryRow(_ viewModel: FileManagerViewModel) -> some View {
        HStack {
            Text("\(viewModel.totalCount) fichier\(viewModel.totalCount > 1 ? "s" : "")")
            Spacer()
            Text(ByteCountFormatter.string(fromByteCount: Int64(viewModel.totalSize), countStyle: .file))
        }
        .font(.caption)
        .foregroundStyle(AppTheme.textSecondary)
    }

    private func fileRow(_ file: AdminManagedFile, _ viewModel: FileManagerViewModel) -> some View {
        HStack(spacing: 12) {
            Image(systemName: symbolName(forExtension: (file.name as NSString).pathExtension))
                .font(.body.weight(.medium))
                .foregroundStyle(AppTheme.brand)
                .frame(width: 24)

            VStack(alignment: .leading, spacing: 4) {
                Text(file.name)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(AppTheme.textPrimary)
                    .lineLimit(1)
                    .truncationMode(.middle)
                HStack(spacing: 10) {
                    Text(ByteCountFormatter.string(fromByteCount: Int64(file.size), countStyle: .file))
                        .font(.caption2)
                        .foregroundStyle(AppTheme.textTertiary)
                    if !file.linkedRequests.isEmpty {
                        Text("Lié à \(file.linkedRequests.count) demande(s)")
                            .font(.caption2)
                            .foregroundStyle(AppTheme.statusOrange)
                    }
                }
            }

            Spacer()

            if viewModel.actioningPath == file.filePath {
                ProgressView().tint(AppTheme.brand)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// Shown next to the title only when storage isn't the local disk — an admin who switched
    /// to WebDAV/S3 should never mistake this listing for being backed by local files, since the
    /// two can diverge (e.g. mid-migration) in ways that matter for delete/rename actions here.
    private func storageModeBadge(_ mode: BookStorageConfig.Mode) -> some View {
        Text(mode.displayName.uppercased())
            .font(.caption2.weight(.bold))
            .foregroundStyle(AppTheme.brand)
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(AppTheme.brand.opacity(0.15), in: .capsule)
    }

    private func symbolName(forExtension ext: String) -> String {
        switch ext.lowercased() {
        case "epub", "mobi", "azw", "azw3": return "book.closed.fill"
        case "pdf": return "doc.richtext.fill"
        case "cbz", "cbr": return "photo.stack.fill"
        case "txt": return "doc.plaintext.fill"
        default: return "doc.fill"
        }
    }
}
