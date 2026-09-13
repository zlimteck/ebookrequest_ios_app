import SwiftUI

struct NewRequestView: View {
    @Environment(SessionManager.self) private var session
    @Environment(\.dismiss) private var dismiss
    @State private var viewModel: NewRequestViewModel?
    @State private var isPresentingScanner = false
    @State private var pendingDirectDownload: PendingDirectDownload?
    @State private var pendingAvailabilityMessage: String?
    @State private var pendingDuplicateWarning: String?
    var initialQuery: String = ""
    var onCreated: (() -> Void)?

    /// What a confirmation dialog is about to trigger — direct-download creates the request
    /// immediately (no review step like the Google Books flow), so it's worth confirming.
    fileprivate enum PendingDirectDownload: Identifiable, Equatable {
        case valentineTitle(ValentineTitleResult)
        case valentineBook(ValentineListingBook)
        case fourtoutici(FourtouticiResult)

        var id: String {
            switch self {
            case .valentineTitle(let r): return "vt-\(r.id)"
            case .valentineBook(let b): return "vb-\(b.id)"
            case .fourtoutici(let r): return "ft-\(r.id)"
            }
        }

        var title: String {
            switch self {
            case .valentineTitle(let r): return r.title
            case .valentineBook(let b): return b.title
            case .fourtoutici(let r): return r.title
            }
        }

        var author: String {
            switch self {
            case .valentineTitle(let r): return r.author ?? "Auteur inconnu"
            case .valentineBook(let b): return b.author ?? "Auteur inconnu"
            case .fourtoutici(let r): return r.author ?? "Auteur inconnu"
            }
        }
    }

    var body: some View {
        ZStack {
            DashboardBackground()

            Group {
                if let viewModel {
                    switch viewModel.step {
                    case .search:
                        searchStep(viewModel)
                    case .form:
                        formStep(viewModel)
                    }
                } else {
                    ProgressView().tint(AppTheme.brand)
                }
            }

            if let viewModel, viewModel.directDownloadState == .downloading {
                ZStack {
                    Color.black.opacity(0.3).ignoresSafeArea()
                    ProgressView("Création et téléchargement…").tint(AppTheme.brand)
                }
            }
        }
        .navigationTitle(AppSection.newRequest.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Annuler") { dismiss() }
            }
            if let viewModel, viewModel.step == .search {
                ToolbarItem(placement: .primaryAction) {
                    sourceModeMenu(viewModel)
                }
                if viewModel.source == .googleBooks {
                    ToolbarItem(placement: .primaryAction) {
                        Button {
                            isPresentingScanner = true
                        } label: {
                            Image(systemName: "barcode.viewfinder")
                        }
                    }
                }
            }
        }
        .fullScreenCover(isPresented: $isPresentingScanner) {
            BarcodeScannerSheet { isbn in
                viewModel?.query = isbn
                Task { await viewModel?.search() }
            }
        }
        .directDownloadConfirmation(
            pendingDirectDownload: $pendingDirectDownload,
            pendingAvailabilityMessage: $pendingAvailabilityMessage,
            pendingDuplicateWarning: $pendingDuplicateWarning,
            viewModel: viewModel
        )
        .alert(
            "Demande créée",
            isPresented: Binding(
                get: { if case .succeeded = viewModel?.directDownloadState { return true }; return false },
                set: { if !$0 { viewModel?.directDownloadState = .idle } }
            )
        ) {
            Button("OK") {
                onCreated?()
                dismiss()
            }
        } message: {
            if case .succeeded(let title) = viewModel?.directDownloadState {
                Text("« \(title) » a été créée et téléchargée.")
            }
        }
        .alert(
            "Échec",
            isPresented: Binding(
                get: { if case .failed = viewModel?.directDownloadState { return true }; return false },
                set: { if !$0 { viewModel?.directDownloadState = .idle } }
            )
        ) {
            Button("OK") { viewModel?.directDownloadState = .idle }
        } message: {
            if case .failed(let message) = viewModel?.directDownloadState {
                Text(message)
            }
        }
        .task {
            if viewModel == nil {
                let newViewModel = NewRequestViewModel(client: session.apiClient, initialQuery: initialQuery)
                viewModel = newViewModel
                await newViewModel.loadGates()
                if !initialQuery.isEmpty {
                    await newViewModel.search()
                }
            }
        }
    }

    @ViewBuilder
    private func searchStep(_ viewModel: NewRequestViewModel) -> some View {
        @Bindable var viewModel = viewModel

        VStack(spacing: 0) {
            List {
                if let error = viewModel.searchError {
                    Text(error).foregroundStyle(AppTheme.statusRed)
                        .listRowBackground(Color.clear)
                }

                if viewModel.source == .googleBooks && viewModel.googleMode == .titleAndAuthor {
                    HStack(spacing: 8) {
                        Image(systemName: "person")
                            .foregroundStyle(AppTheme.textTertiary)
                        TextField("Auteur", text: $viewModel.googleAuthorQuery)
                            .foregroundStyle(AppTheme.textPrimary)
                            .textInputAutocapitalization(.words)
                            .autocorrectionDisabled()
                            .onSubmit { Task { await viewModel.search() } }
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .background(AppTheme.pillFill, in: .capsule)
                    .overlay(Capsule().stroke(AppTheme.cardBorder, lineWidth: 1))
                    .listRowInsets(EdgeInsets(top: 4, leading: 20, bottom: 4, trailing: 20))
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)
                }

                switch viewModel.source {
                case .googleBooks:
                    ForEach(viewModel.results) { book in
                        googleBookRow(book, viewModel: viewModel)
                    }
                case .valentine:
                    switch viewModel.valentineMode {
                    case .title:
                        ForEach(viewModel.valentineTitleResults) { result in
                            valentineTitleRow(result)
                        }
                    case .author, .series:
                        ForEach(viewModel.valentineMatches) { match in
                            valentineMatchRow(match, viewModel: viewModel)
                        }
                    }
                case .fourtoutici:
                    ForEach(viewModel.fourtouticiResults) { result in
                        fourtouticiRow(result)
                    }
                }
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .overlay {
                if isCurrentResultListEmpty(viewModel) && !viewModel.isSearching && !viewModel.query.isEmpty && viewModel.searchError == nil {
                    ContentUnavailableView.search(text: viewModel.query)
                }
            }
        }
        .searchable(text: $viewModel.query, placement: .navigationBarDrawer(displayMode: .always), prompt: searchPrompt(viewModel))
        .onSubmit(of: .search) { Task { await viewModel.search() } }
        .onChange(of: viewModel.query) { _, newQuery in
            Task {
                try? await Task.sleep(for: .milliseconds(400))
                if viewModel.query == newQuery { await viewModel.search() }
            }
        }
        .onChange(of: viewModel.source) { _, _ in Task { await viewModel.search() } }
        .onChange(of: viewModel.googleMode) { _, _ in Task { await viewModel.search() } }
        .onChange(of: viewModel.valentineMode) { _, _ in Task { await viewModel.search() } }
        .onChange(of: viewModel.googleAuthorQuery) { _, newAuthor in
            Task {
                try? await Task.sleep(for: .milliseconds(400))
                if viewModel.googleAuthorQuery == newAuthor { await viewModel.search() }
            }
        }
        .navigationDestination(for: ValentineMatch.self) { match in
            valentineListingView(match, viewModel: viewModel)
        }
    }

    private func isCurrentResultListEmpty(_ viewModel: NewRequestViewModel) -> Bool {
        switch viewModel.source {
        case .googleBooks: return viewModel.results.isEmpty
        case .valentine:
            switch viewModel.valentineMode {
            case .title: return viewModel.valentineTitleResults.isEmpty
            case .author, .series: return viewModel.valentineMatches.isEmpty
            }
        case .fourtoutici: return viewModel.fourtouticiResults.isEmpty
        }
    }

    private func searchPrompt(_ viewModel: NewRequestViewModel) -> String {
        switch viewModel.source {
        case .googleBooks:
            switch viewModel.googleMode {
            case .author: return "Nom de l'auteur"
            case .titleAndAuthor: return "Titre du livre"
            case .title: return "Titre, auteur ou ISBN"
            }
        case .valentine:
            switch viewModel.valentineMode {
            case .title: return "Titre du livre"
            case .author: return "Nom de l'auteur"
            case .series: return "Nom de la série"
            }
        case .fourtoutici: return "Titre du livre"
        }
    }

    // MARK: Source/mode menu

    /// Native toolbar `Menu` (matching the filter buttons used elsewhere in the app, e.g.
    /// `RequestListView`) rather than a pill row — a `Picker` nested inside a `Menu` renders
    /// as its own submenu automatically, so this stays a single flat button.
    private func sourceModeMenu(_ viewModel: NewRequestViewModel) -> some View {
        @Bindable var viewModel = viewModel
        return Menu {
            Picker("Source", selection: $viewModel.source) {
                Text(SearchSource.googleBooks.displayName).tag(SearchSource.googleBooks)
                if viewModel.isValentineAvailable {
                    Text(SearchSource.valentine.displayName).tag(SearchSource.valentine)
                }
                if viewModel.isFourtouticiAvailable {
                    Text(SearchSource.fourtoutici.displayName).tag(SearchSource.fourtoutici)
                }
            }

            switch viewModel.source {
            case .googleBooks:
                Picker("Mode", selection: $viewModel.googleMode) {
                    ForEach(GoogleSearchMode.allCases) { mode in
                        Text(mode.displayName).tag(mode)
                    }
                }
            case .valentine:
                Picker("Mode", selection: $viewModel.valentineMode) {
                    ForEach(ValentineSearchMode.allCases) { mode in
                        Text(mode.displayName).tag(mode)
                    }
                }
            case .fourtoutici:
                EmptyView()
            }
        } label: {
            Label("Source", systemImage: "line.3.horizontal.decrease.circle")
        }
    }

    // MARK: Result rows

    private func googleBookRow(_ book: GoogleBookResult, viewModel: NewRequestViewModel) -> some View {
        Button {
            viewModel.select(book)
        } label: {
            HStack(spacing: 12) {
                AsyncImage(url: book.volumeInfo.imageLinks?.thumbnail?.secureImageURL) { phase in
                    if let image = phase.image {
                        image.resizable().aspectRatio(contentMode: .fill)
                    } else {
                        Image(systemName: "book.closed").foregroundStyle(AppTheme.textTertiary)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                    }
                }
                .frame(width: 40, height: 56)
                .background(AppTheme.imagePlaceholderFill, in: .rect(cornerRadius: 6))
                .clipShape(.rect(cornerRadius: 6))

                VStack(alignment: .leading) {
                    Text(book.volumeInfo.title).font(.body.weight(.medium)).foregroundStyle(AppTheme.textPrimary).lineLimit(2)
                    Text(book.authorsText).font(.subheadline).foregroundStyle(AppTheme.textSecondary)
                }
            }
        }
        .buttonStyle(.plain)
        .dashboardCard(cornerRadius: 14, padding: 10)
        .listRowBackground(Color.clear)
        .listRowSeparator(.hidden)
    }

    private func valentineTitleRow(_ result: ValentineTitleResult) -> some View {
        Button {
            pendingDirectDownload = .valentineTitle(result)
        } label: {
            sourceResultLabel(title: result.title, subtitle: result.author)
        }
        .buttonStyle(.plain)
        .dashboardCard(cornerRadius: 14, padding: 10)
        .listRowBackground(Color.clear)
        .listRowSeparator(.hidden)
    }

    private func valentineMatchRow(_ match: ValentineMatch, viewModel: NewRequestViewModel) -> some View {
        // The listing fetch itself is triggered by `valentineListingView`'s own `.task`
        // rather than a tap-time side effect here — a `.simultaneousGesture` alongside a
        // `NavigationLink` is not reliably guaranteed to fire, and did in practice appear to
        // silently drop the fetch (server-side confirmed working via the web app).
        // Direct `List` child: the system already draws a disclosure chevron for this
        // `NavigationLink`, so no manual one is added here — would double up otherwise.
        NavigationLink(value: match) {
            sourceResultLabel(title: match.name, subtitle: match.hint)
        }
        .buttonStyle(.plain)
        .dashboardCard(cornerRadius: 14, padding: 10)
        .listRowBackground(Color.clear)
        .listRowSeparator(.hidden)
    }

    private func fourtouticiRow(_ result: FourtouticiResult) -> some View {
        Button {
            pendingDirectDownload = .fourtoutici(result)
        } label: {
            sourceResultLabel(title: result.title, subtitle: result.author)
        }
        .buttonStyle(.plain)
        .dashboardCard(cornerRadius: 14, padding: 10)
        .listRowBackground(Color.clear)
        .listRowSeparator(.hidden)
    }

    private func sourceResultLabel(title: String, subtitle: String?) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.body.weight(.medium)).foregroundStyle(AppTheme.textPrimary)
            if let subtitle, !subtitle.isEmpty {
                Text(subtitle).font(.subheadline).foregroundStyle(AppTheme.textSecondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: Valentine listing (2nd step of author/série mode)

    private func valentineListingView(_ match: ValentineMatch, viewModel: NewRequestViewModel) -> some View {
        List {
            if let error = viewModel.searchError {
                Text(error).foregroundStyle(AppTheme.statusRed)
                    .listRowBackground(Color.clear)
            }
            if viewModel.isLoadingListing {
                ProgressView().tint(AppTheme.brand).frame(maxWidth: .infinity)
                    .listRowBackground(Color.clear)
            }
            ForEach(viewModel.valentineListing) { book in
                Button {
                    pendingDirectDownload = .valentineBook(book)
                } label: {
                    sourceResultLabel(title: book.title, subtitle: book.author)
                }
                .buttonStyle(.plain)
                .dashboardCard(cornerRadius: 14, padding: 10)
                .listRowBackground(Color.clear)
                .listRowSeparator(.hidden)
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .overlay {
            if viewModel.valentineListing.isEmpty && !viewModel.isLoadingListing {
                ContentUnavailableView("Aucun livre trouvé", systemImage: "books.vertical")
            }
        }
        .navigationTitle(match.name)
        .navigationBarTitleDisplayMode(.inline)
        .background(DashboardBackground())
        .task(id: match.id) {
            await viewModel.openValentineMatch(match)
        }
        // `pendingDirectDownload` is set by a tap on *this* pushed screen — the confirmation
        // dialog attached only on the NavigationStack's root (in `body`) does not reliably
        // present while this destination is on top; it silently waits until the user pops back.
        // Attaching the same presentation here as well fixes that (confirmed: without this,
        // the dialog only appeared after tapping the back button).
        .directDownloadConfirmation(
            pendingDirectDownload: $pendingDirectDownload,
            pendingAvailabilityMessage: $pendingAvailabilityMessage,
            pendingDuplicateWarning: $pendingDuplicateWarning,
            viewModel: viewModel
        )
    }

    @ViewBuilder
    private func formStep(_ viewModel: NewRequestViewModel) -> some View {
        @Bindable var viewModel = viewModel
        Form {
            if let book = viewModel.selectedBook {
                Section {
                    HStack(alignment: .top, spacing: 12) {
                        AsyncImage(url: book.volumeInfo.imageLinks?.thumbnail?.secureImageURL) { phase in
                            if let image = phase.image {
                                image.resizable().aspectRatio(contentMode: .fill)
                            } else {
                                Image(systemName: "book.closed").foregroundStyle(AppTheme.textTertiary)
                                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                            }
                        }
                        .frame(width: 60, height: 84)
                        .background(AppTheme.imagePlaceholderFill, in: .rect(cornerRadius: 8))
                        .clipShape(.rect(cornerRadius: 8))

                        VStack(alignment: .leading, spacing: 4) {
                            Text(book.volumeInfo.title).font(.headline).foregroundStyle(AppTheme.textPrimary)
                            Text(book.authorsText).font(.subheadline).foregroundStyle(AppTheme.textSecondary)
                        }
                    }
                    Button("Choisir un autre livre") { viewModel.step = .search }
                }
                .listRowBackground(AppTheme.cardFill)

                if let duplicateWarning = viewModel.duplicateWarning {
                    Section {
                        Label(duplicateWarning, systemImage: "exclamationmark.triangle.fill")
                            .foregroundStyle(AppTheme.statusOrange)
                    }
                    .listRowBackground(AppTheme.cardFill)
                }
                if let availabilityMessage = viewModel.availabilityMessage {
                    Section {
                        Label(availabilityMessage, systemImage: "checkmark.circle.fill")
                            .foregroundStyle(AppTheme.statusGreen)
                    }
                    .listRowBackground(AppTheme.cardFill)
                }

                Section("Préférences") {
                    Picker("Format", selection: $viewModel.format) {
                        ForEach(RequestFormat.allCases) { format in
                            Text(format.displayName).tag(format)
                        }
                    }
                    Picker("Catégorie", selection: $viewModel.category) {
                        ForEach(RequestCategory.allCases.filter { $0 != .unspecified }) { category in
                            Text(category.displayName).tag(category)
                        }
                    }
                }
                .listRowBackground(AppTheme.cardFill)

                if let submitError = viewModel.submitError {
                    Section {
                        Text(submitError).foregroundStyle(AppTheme.statusRed)
                    }
                    .listRowBackground(AppTheme.cardFill)
                }

                Section {
                    Button {
                        Task {
                            if await viewModel.submit() {
                                onCreated?()
                                dismiss()
                            }
                        }
                    } label: {
                        if viewModel.isSubmitting {
                            ProgressView().tint(.white).frame(maxWidth: .infinity)
                        } else {
                            Text("Envoyer la demande").frame(maxWidth: .infinity)
                        }
                    }
                    .tint(AppTheme.brand)
                    .disabled(viewModel.isSubmitting || viewModel.duplicateWarning != nil)
                }
                .listRowBackground(AppTheme.cardFill)
            }
        }
        .scrollContentBackground(.hidden)
    }
}

private extension View {
    /// Attach this on every screen that can set `pendingDirectDownload` (not just the
    /// `NewRequestView` root) — a `.confirmationDialog` bound to state mutated from a
    /// `navigationDestination`-pushed screen does not reliably present while that screen is on
    /// top; SwiftUI defers it until the user pops back to the view the modifier lives on. See
    /// `valentineListingView` for the concrete symptom this fixes.
    func directDownloadConfirmation(
        pendingDirectDownload: Binding<NewRequestView.PendingDirectDownload?>,
        pendingAvailabilityMessage: Binding<String?>,
        pendingDuplicateWarning: Binding<String?>,
        viewModel: NewRequestViewModel?
    ) -> some View {
        self
            .confirmationDialog(
                "Créer la demande « \(pendingDirectDownload.wrappedValue?.title ?? "") » ?",
                isPresented: Binding(
                    get: { pendingDirectDownload.wrappedValue != nil },
                    set: { if !$0 { pendingDirectDownload.wrappedValue = nil } }
                ),
                titleVisibility: .visible
            ) {
                if pendingDuplicateWarning.wrappedValue == nil {
                    Button("Créer et télécharger") {
                        guard let pending = pendingDirectDownload.wrappedValue else { return }
                        pendingDirectDownload.wrappedValue = nil
                        Task {
                            switch pending {
                            case .valentineTitle(let result): await viewModel?.directDownload(result)
                            case .valentineBook(let book): await viewModel?.directDownload(book)
                            case .fourtoutici(let result): await viewModel?.directDownload(result)
                            }
                        }
                    }
                }
                Button("Annuler", role: .cancel) { pendingDirectDownload.wrappedValue = nil }
            } message: {
                VStack(alignment: .leading) {
                    if let warning = pendingDuplicateWarning.wrappedValue {
                        Text(warning)
                    } else {
                        Text("Contourne Google Books : la demande est créée et le téléchargement lancé immédiatement, sans étape de relecture.")
                        if let availability = pendingAvailabilityMessage.wrappedValue {
                            Text(availability)
                        }
                    }
                }
            }
            .onChange(of: pendingDirectDownload.wrappedValue) { _, newValue in
                pendingAvailabilityMessage.wrappedValue = nil
                pendingDuplicateWarning.wrappedValue = nil
                guard let newValue, let viewModel else { return }
                Task {
                    async let availability = viewModel.checkAvailabilityMessage(title: newValue.title, author: newValue.author)
                    async let duplicate = viewModel.checkDuplicateWarning(title: newValue.title, author: newValue.author)
                    let (availabilityMessage, duplicateWarning) = await (availability, duplicate)
                    // Only apply if still confirming the same item (the user could have
                    // dismissed and tapped a different result before this returns).
                    if pendingDirectDownload.wrappedValue?.id == newValue.id {
                        pendingAvailabilityMessage.wrappedValue = availabilityMessage
                        pendingDuplicateWarning.wrappedValue = duplicateWarning
                    }
                }
            }
    }
}
