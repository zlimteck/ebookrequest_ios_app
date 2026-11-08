import SwiftUI

struct ConnectorsSearchView: View {
    let requestId: String
    var onCompleted: () -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var viewModel: ConnectorsSearchViewModel

    init(requestId: String, initialQuery: String, client: APIClient, onCompleted: @escaping () -> Void) {
        self.requestId = requestId
        self.onCompleted = onCompleted
        _viewModel = State(initialValue: ConnectorsSearchViewModel(requestId: requestId, initialQuery: initialQuery, client: client))
    }

    var body: some View {
        ZStack {
            DashboardBackground()

            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    searchBar
                    if let error = viewModel.errorMessage {
                        Text(error).font(.footnote).foregroundStyle(AppTheme.statusRed)
                    }
                    if viewModel.hasSearched {
                        connectorSection(
                            title: "Valentine", systemImage: "v.circle",
                            state: viewModel.valentineState, isLoading: viewModel.isSearching,
                            quotaText: valentineQuotaText
                        ) {
                            ForEach(viewModel.valentineResults) { result in
                                valentineRow(result)
                            }
                        }
                        connectorSection(
                            title: "Anna's Archive", systemImage: "a.circle",
                            state: viewModel.annasState, isLoading: viewModel.isSearching,
                            manualSearchUrl: viewModel.annasManualSearchUrl
                        ) {
                            ForEach(viewModel.annasResults) { result in
                                mirrorRow(result)
                            }
                        }
                        connectorSection(
                            title: "LibGen", systemImage: "l.circle",
                            state: viewModel.libgenState, isLoading: viewModel.isSearching
                        ) {
                            ForEach(viewModel.libgenResults) { result in
                                mirrorRow(result)
                            }
                        }
                        connectorSection(
                            title: "Fourtoutici", systemImage: "f.circle",
                            state: viewModel.fourtouticiState, isLoading: viewModel.isSearching
                        ) {
                            ForEach(viewModel.fourtouticiResults) { result in
                                fourtouticiRow(result)
                            }
                        }
                        connectorSection(
                            title: "Ultim-Zone", systemImage: "u.circle",
                            state: viewModel.ultimZoneState, isLoading: viewModel.isSearching
                        ) {
                            ForEach(viewModel.ultimZoneResults) { result in
                                ultimZoneRow(result)
                            }
                        }
                        connectorSection(
                            title: "Prowlarr", systemImage: "p.circle",
                            state: viewModel.prowlarrState, isLoading: viewModel.isSearching
                        ) {
                            ForEach(viewModel.prowlarrResults) { result in
                                prowlarrRow(result)
                            }
                        }
                    }
                }
                .padding(20)
            }
        }
        .navigationTitle("Rechercher sur les connecteurs")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Fermer") { dismiss() }
            }
        }
        .task {
            await viewModel.loadQuota()
            await viewModel.search()
        }
        .onChange(of: viewModel.didComplete) { _, didComplete in
            if didComplete {
                onCompleted()
                dismiss()
            }
        }
    }

    private var valentineQuotaText: String? {
        guard let quota = viewModel.valentineQuota, quota.error == nil, let remaining = quota.remaining else { return nil }
        if let total = quota.total {
            return "\(remaining) / \(total) restants"
        }
        return "\(remaining) restants"
    }

    private var searchBar: some View {
        HStack(spacing: 10) {
            TextField("Titre à rechercher", text: $viewModel.query)
                .textFieldStyle(.plain)
                .padding(12)
                .background(AppTheme.cardFill, in: .rect(cornerRadius: 12))
                .onSubmit { Task { await viewModel.search() } }

            Button {
                Task { await viewModel.search() }
            } label: {
                if viewModel.isSearching {
                    ProgressView().tint(.white)
                } else {
                    Image(systemName: "magnifyingglass")
                }
            }
            .buttonStyle(.borderedProminent)
            .tint(AppTheme.brand)
            .disabled(viewModel.isSearching)
        }
    }

    @ViewBuilder
    private func connectorSection<Content: View>(
        title: String,
        systemImage: String,
        state: ConnectorsSearchViewModel.ConnectorState,
        isLoading: Bool,
        quotaText: String? = nil,
        manualSearchUrl: String? = nil,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 6) {
                Image(systemName: systemImage).foregroundStyle(AppTheme.brand)
                Text(title).font(.subheadline.weight(.semibold)).foregroundStyle(AppTheme.textPrimary)
                Spacer()
                if isLoading {
                    ProgressView().tint(AppTheme.brand)
                } else if let quotaText {
                    Text(quotaText).font(.caption).foregroundStyle(AppTheme.textSecondary)
                }
            }

            if !isLoading {
                if state.disabled {
                    Text("Connecteur désactivé").font(.caption).foregroundStyle(AppTheme.textTertiary)
                } else if state.unavailable {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Source inaccessible").font(.caption).foregroundStyle(AppTheme.textTertiary)
                        if let manualSearchUrl, let url = URL(string: manualSearchUrl) {
                            Link("Rechercher manuellement", destination: url)
                                .font(.caption.weight(.semibold))
                        }
                    }
                } else {
                    content()
                }
            }
        }
        .dashboardCard()
    }

    private func valentineRow(_ result: AdminValentineSearchResult) -> some View {
        resultRow(
            title: result.title, author: result.author, detail: result.size,
            coverURL: result.cover?.secureImageURL, externalURL: result.valentineUrl.flatMap(URL.init(string:)),
            isDownloading: viewModel.downloadingId == result.id
        ) {
            Task { await viewModel.download(valentine: result) }
        }
    }

    private func mirrorRow(_ result: AdminMirrorSearchResult) -> some View {
        let detail = [result.format, result.size, result.year, result.lang].compactMap { $0 }.joined(separator: " · ")
        return resultRow(
            title: result.title, author: result.author, detail: detail.isEmpty ? nil : detail,
            coverURL: result.cover?.secureImageURL, externalURL: result.annaUrl.flatMap(URL.init(string:)),
            isDownloading: viewModel.downloadingId == result.id
        ) {
            Task { await viewModel.download(mirror: result) }
        }
    }

    /// No download action — Ultim-Zone only lists forum topics with links to third-party hosts,
    /// the admin has to open the topic and fetch the file by hand (matches the web admin's own
    /// row: title + category + a single "open" link, nothing else).
    private func ultimZoneRow(_ result: AdminUltimZoneSearchResult) -> some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(result.title).font(.subheadline.weight(.medium)).foregroundStyle(AppTheme.textPrimary).lineLimit(2)
                if let category = result.category, !category.isEmpty {
                    Text(category).font(.caption2).foregroundStyle(AppTheme.textTertiary)
                }
            }
            Spacer()
            if let urlString = result.annaUrl, let url = URL(string: urlString) {
                Link(destination: url) {
                    Label("Ouvrir le topic", systemImage: "arrow.up.right.square")
                        .labelStyle(.iconOnly)
                }
                .foregroundStyle(AppTheme.textSecondary)
            }
        }
        .padding(.vertical, 4)
    }

    private func fourtouticiRow(_ result: AdminFourtouticiSearchResult) -> some View {
        let detail = [result.format, result.size, result.year].compactMap { $0 }.joined(separator: " · ")
        return resultRow(
            title: result.title, author: result.author, detail: detail.isEmpty ? nil : detail,
            coverURL: nil, externalURL: nil,
            isDownloading: viewModel.downloadingId == result.id
        ) {
            Task { await viewModel.download(fourtoutici: result) }
        }
    }

    private func prowlarrRow(_ result: ProwlarrResult) -> some View {
        let sizeText = result.size.map { ByteCountFormatter.string(fromByteCount: Int64($0), countStyle: .file) }
        let detail = [result.indexer, sizeText, result.seeders.map { "\($0) seeders" }].compactMap { $0 }.joined(separator: " · ")
        return resultRow(
            title: result.title, author: result.author, detail: detail.isEmpty ? nil : detail,
            coverURL: nil, externalURL: nil,
            isDownloading: viewModel.downloadingId == result.id
        ) {
            Task { await viewModel.download(prowlarr: result) }
        }
    }

    private func resultRow(
        title: String, author: String?, detail: String?,
        coverURL: URL?, externalURL: URL?,
        isDownloading: Bool,
        onDownload: @escaping () -> Void
    ) -> some View {
        HStack(spacing: 12) {
            AsyncImage(url: coverURL) { phase in
                if let image = phase.image {
                    image.resizable().aspectRatio(contentMode: .fill)
                } else {
                    Image(systemName: "book.closed").foregroundStyle(AppTheme.textTertiary)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
            .frame(width: 36, height: 50)
            .background(AppTheme.imagePlaceholderFill, in: .rect(cornerRadius: 6))
            .clipShape(.rect(cornerRadius: 6))

            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.subheadline.weight(.medium)).foregroundStyle(AppTheme.textPrimary).lineLimit(2)
                if let author, !author.isEmpty {
                    Text(author).font(.caption).foregroundStyle(AppTheme.textSecondary)
                }
                if let detail, !detail.isEmpty {
                    Text(detail).font(.caption2).foregroundStyle(AppTheme.textTertiary)
                }
            }

            Spacer()

            if let externalURL {
                Link(destination: externalURL) {
                    Image(systemName: "arrow.up.right.square")
                }
                .foregroundStyle(AppTheme.textSecondary)
            }

            Button {
                onDownload()
            } label: {
                if isDownloading {
                    ProgressView()
                } else {
                    Image(systemName: "arrow.down.circle.fill")
                }
            }
            .disabled(isDownloading)
            .tint(AppTheme.statusGreen)
        }
        .padding(.vertical, 4)
    }
}
