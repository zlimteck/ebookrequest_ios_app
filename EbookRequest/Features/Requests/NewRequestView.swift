import SwiftUI

struct NewRequestView: View {
    @Environment(SessionManager.self) private var session
    @Environment(\.dismiss) private var dismiss
    @State private var viewModel: NewRequestViewModel?
    @State private var isPresentingScanner = false
    @State private var isPresentingOptionsSheet = false
    @State private var pendingDirectDownload: PendingDirectDownload?
    @State private var pendingAvailabilityMessage: String?
    @State private var pendingDuplicateWarning: String?
    var initialQuery: String = ""
    /// Lets a caller land directly in Google Books' "Auteur" search mode instead of the default
    /// "Titre" — used by `AuthorsView`'s "Demander un livre" button, where `initialQuery` is an
    /// author's name rather than a title and a plain title search would return poor matches.
    var initialGoogleMode: GoogleSearchMode = .title
    var onCreated: (() -> Void)?

    /// What a confirmation dialog is about to trigger — direct-download creates the request
    /// immediately (no review step like the Google Books flow), so it's worth confirming.
    fileprivate enum PendingDirectDownload: Identifiable, Equatable {
        case valentineTitle(ValentineTitleResult)
        case valentineBook(ValentineListingBook)
        case fourtoutici(FourtouticiResult)
        case prowlarr(ProwlarrResult)

        var id: String {
            switch self {
            case .valentineTitle(let r): return "vt-\(r.id)"
            case .valentineBook(let b): return "vb-\(b.id)"
            case .fourtoutici(let r): return "ft-\(r.id)"
            case .prowlarr(let r): return "pw-\(r.id)"
            }
        }

        var title: String {
            switch self {
            case .valentineTitle(let r): return r.title
            case .valentineBook(let b): return b.title
            case .fourtoutici(let r): return r.title
            case .prowlarr(let r): return r.title
            }
        }

        var author: String {
            switch self {
            case .valentineTitle(let r): return r.author ?? "Auteur inconnu"
            case .valentineBook(let b): return b.author ?? "Auteur inconnu"
            case .fourtoutici(let r): return r.author ?? "Auteur inconnu"
            case .prowlarr(let r): return r.author ?? "Auteur inconnu"
            }
        }

        /// Only Prowlarr's download stays asynchronous (torrent grab) — drives the confirmation
        /// dialog's wording below.
        var isAsyncDownload: Bool {
            if case .prowlarr = self { return true }
            return false
        }
    }

    var body: some View {
        ZStack {
            DashboardBackground()

            Group {
                if let viewModel {
                    if viewModel.source == .manual {
                        manualStep(viewModel)
                    } else {
                        switch viewModel.step {
                        case .search:
                            searchStep(viewModel)
                        case .form:
                            formStep(viewModel)
                        }
                    }
                } else {
                    ProgressView().tint(AppTheme.brand)
                }
            }

        }
        .directDownloadingOverlay(viewModel)
        .navigationTitle(AppSection.newRequest.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button {
                    dismiss()
                } label: {
                    Label("Fermer", systemImage: "xmark")
                        .labelStyle(.iconOnly)
                        .font(.system(size: 17, weight: .semibold))
                }
            }
            if let viewModel, viewModel.calibreEnabled || viewModel.isAdmin {
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        isPresentingOptionsSheet = true
                    } label: {
                        Label("Options avancées", systemImage: viewModel.hasAdvancedOptionsSelection ? "gearshape.fill" : "gearshape")
                            .labelStyle(.iconOnly)
                            .font(.system(size: 17, weight: .semibold))
                    }
                }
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
                            Label("Scanner un code-barres", systemImage: "barcode.viewfinder")
                                .labelStyle(.iconOnly)
                                .font(.system(size: 17, weight: .semibold))
                        }
                    }
                }
            }
        }
        .fullScreenCover(isPresented: $isPresentingScanner) {
            BarcodeScannerSheet { isbn in
                // The scanner button only shows in `.googleBooks` source, but `googleMode` can
                // still be left on "Auteur"/"Titre + auteur" from a previous search — in which
                // case the scanned ISBN was sent as an author name (or combined with a leftover
                // author query) instead of a plain query, and the server's ISBN detection (which
                // only looks at a bare `q`) never got a chance to kick in. Force `.title` so a
                // scan always searches the ISBN itself, regardless of whatever mode was active.
                viewModel?.googleMode = .title
                viewModel?.query = isbn
                Task { await viewModel?.search() }
            }
        }
        .sheet(isPresented: $isPresentingOptionsSheet) {
            if let viewModel {
                NavigationStack {
                    advancedOptionsSheet(viewModel)
                }
            }
        }
        .directDownloadConfirmation(
            pendingDirectDownload: $pendingDirectDownload,
            pendingAvailabilityMessage: $pendingAvailabilityMessage,
            pendingDuplicateWarning: $pendingDuplicateWarning,
            viewModel: viewModel
        )
        .directDownloadResultAlerts(viewModel: viewModel) {
            onCreated?()
            dismiss()
        }
        // Handoff: donates the in-progress Google Books search so it can be picked up on another
        // of the user's devices (`RequestListView`'s `.continueSearchHandoff` listener re-opens
        // this sheet there, pre-filled). Only while actually on the search step with something
        // typed — an empty or already-submitted search isn't worth resuming elsewhere.
        .userActivity(
            HandoffActivityType.search,
            isActive: viewModel?.step == .search && !(viewModel?.query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ?? true)
        ) { activity in
            guard let query = viewModel?.query else { return }
            activity.title = "Recherche « \(query) »"
            activity.userInfo = ["query": query]
            activity.isEligibleForHandoff = true
        }
        .task {
            if viewModel == nil {
                // `initialQuery` is applied here, AFTER the view (and its `.searchable` search
                // bar) has already appeared, rather than passed into the view model's init —
                // `.searchable(text:)`'s backing UISearchBar syncs its displayed text
                // asynchronously, and a value already set before the search bar exists for the
                // first time can silently fail to show up (the `@State`/binding is correct, the
                // UIKit text field just never picks it up). Setting it a beat after first
                // appearance, once the search bar actually exists on screen, avoids that race.
                let newViewModel = NewRequestViewModel(
                    client: session.apiClient,
                    isAdmin: session.currentUser?.isAdmin ?? false
                )
                viewModel = newViewModel
                await newViewModel.loadGates()
                if !initialQuery.isEmpty {
                    try? await Task.sleep(for: .milliseconds(100))
                    newViewModel.googleMode = initialGoogleMode
                    newViewModel.query = initialQuery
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
                case .prowlarr:
                    ForEach(viewModel.prowlarrResults) { result in
                        prowlarrRow(result)
                    }
                case .manual:
                    EmptyView() // Never reached — `body` routes `.manual` to `manualStep` directly.
                }
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .overlay {
                // Previously showed nothing at all while `isSearching` — a scan (or any search)
                // left a blank list for however long the request took, easy to mistake for a
                // frozen screen rather than an in-progress one.
                if isCurrentResultListEmpty(viewModel) && viewModel.isSearching {
                    VStack(spacing: 10) {
                        ProgressView().tint(AppTheme.brand)
                        Text("Recherche en cours…")
                            .font(.subheadline)
                            .foregroundStyle(AppTheme.textSecondary)
                    }
                } else if isCurrentResultListEmpty(viewModel) && !viewModel.isSearching && !viewModel.query.isEmpty && viewModel.searchError == nil {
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

    // MARK: Advanced options (Calibre-Web shelves, admin target user)
    //
    // A dedicated sheet (opened from the toolbar) rather than sections inline in every result
    // list — those sections, always expanded, competed for space with the actual results and
    // even overlapped the "no results" empty state. One button, available in every search mode
    // and in the review form, applies to whichever download/request gets confirmed next. Named
    // generically ("Options avancées", gearshape icon) rather than after shelves specifically
    // since it now also hosts the admin-only "submit on behalf of" picker.

    private func advancedOptionsSheet(_ viewModel: NewRequestViewModel) -> some View {
        ZStack {
            DashboardBackground()

            Form {
                if viewModel.isAdmin && !viewModel.adminUsers.isEmpty {
                    Section {
                        Picker("Pour le compte de", selection: Binding(
                            get: { viewModel.adminTargetUserId },
                            set: { viewModel.adminTargetUserId = $0 }
                        )) {
                            Text("Moi-même").tag(String?.none)
                            ForEach(viewModel.adminUsers) { user in
                                Text(user.username).tag(String?.some(user.id))
                            }
                        }
                    } header: {
                        Text("Demande")
                    } footer: {
                        Text("S'applique à la demande créée ensuite, quel que soit le mode de recherche.")
                    }
                    .listRowBackground(AppTheme.cardFill)
                }

                if viewModel.calibreEnabled && !viewModel.calibreShelves.isEmpty {
                    Section {
                        ForEach(viewModel.calibreShelves) { shelf in
                            Toggle(isOn: Binding(
                                get: { viewModel.selectedShelves.contains(shelf.name) },
                                set: { _ in viewModel.toggleOwnShelf(shelf.name) }
                            )) {
                                HStack {
                                    Text(shelf.name)
                                    if shelf.isDefault {
                                        Text("par défaut").font(.caption2).foregroundStyle(AppTheme.textTertiary)
                                    }
                                }
                            }
                        }
                    } header: {
                        Text("Étagères Calibre-Web")
                    } footer: {
                        Text("Laisse vide pour utiliser ton étagère par défaut.")
                    }
                    .listRowBackground(AppTheme.cardFill)
                }

                if viewModel.isAdmin && !viewModel.shelfTargetUsers.isEmpty {
                    Section("Pousser aussi vers d'autres utilisateurs") {
                        ForEach(viewModel.shelfTargetUsers) { target in
                            DisclosureGroup(target.username) {
                                ForEach(target.shelves) { shelf in
                                    Toggle(shelf.name, isOn: Binding(
                                        get: { viewModel.extraShelfSelections[target.id]?.contains(shelf.name) == true },
                                        set: { _ in viewModel.toggleExtraShelf(userId: target.id, shelf: shelf.name) }
                                    ))
                                }
                            }
                        }
                    }
                    .listRowBackground(AppTheme.cardFill)
                }

                if !viewModel.calibreEnabled && viewModel.shelfTargetUsers.isEmpty && viewModel.adminUsers.isEmpty {
                    Section {
                        Text("Rien à configurer ici pour l'instant.")
                            .foregroundStyle(AppTheme.textSecondary)
                    }
                    .listRowBackground(AppTheme.cardFill)
                }
            }
            .scrollContentBackground(.hidden)
        }
        .navigationTitle("Options avancées")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("OK") { isPresentingOptionsSheet = false }
            }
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
        case .prowlarr: return viewModel.prowlarrResults.isEmpty
        case .manual: return false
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
        case .prowlarr: return "Titre, auteur, mots-clés…"
        case .manual: return ""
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
                if viewModel.isProwlarrAvailable {
                    Text(SearchSource.prowlarr.displayName).tag(SearchSource.prowlarr)
                }
                if viewModel.isManualModeAvailable {
                    Text(SearchSource.manual.displayName).tag(SearchSource.manual)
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
            case .fourtoutici, .prowlarr, .manual:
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
                    Text(book.volumeInfo.title).font(.body.weight(.medium)).foregroundStyle(AppTheme.textPrimary)
                    Text(book.authorsText).font(.subheadline).foregroundStyle(AppTheme.textSecondary)
                    if let meta = book.volumeInfo.metaText {
                        Text(meta).font(.caption).foregroundStyle(AppTheme.textTertiary)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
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

    private func prowlarrRow(_ result: ProwlarrResult) -> some View {
        Button {
            pendingDirectDownload = .prowlarr(result)
        } label: {
            VStack(alignment: .leading, spacing: 2) {
                Text(SceneReleaseTitleFormatter.displayTitle(result.title))
                    .font(.body.weight(.medium))
                    .foregroundStyle(AppTheme.textPrimary)
                Text(prowlarrMeta(result))
                    .font(.subheadline)
                    .foregroundStyle(AppTheme.textSecondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .dashboardCard(cornerRadius: 14, padding: 10)
        .listRowBackground(Color.clear)
        .listRowSeparator(.hidden)
    }

    private func prowlarrMeta(_ result: ProwlarrResult) -> String {
        [result.indexer, formatBytes(result.size), result.seeders.map { "\($0) seeds" }]
            .compactMap { $0 }
            .joined(separator: " · ")
    }

    /// Raw bytes (Prowlarr) → readable string, unlike Valentine/Fourtoutici which already send
    /// a formatted string server-side.
    private func formatBytes(_ bytes: Int?) -> String? {
        guard let bytes, bytes > 0 else { return nil }
        if bytes >= 1_073_741_824 {
            return String(format: "%.1f Go", Double(bytes) / 1_073_741_824)
        }
        return String(format: "%.0f Mo", Double(bytes) / 1_048_576)
    }

    private func sourceResultLabel(title: String, subtitle: String?) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.body.weight(.medium)).foregroundStyle(AppTheme.textPrimary)
            if let subtitle, !subtitle.isEmpty {
                Text(subtitle).font(.subheadline).foregroundStyle(AppTheme.textSecondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        // Without this, the Button's tap area hugs the rendered text glyphs instead of the
        // full row — tapping the empty space to the right of a short title/subtitle did
        // nothing, only the text itself was tappable.
        .contentShape(Rectangle())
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
        // `NewRequestView`'s own `.toolbar` doesn't carry over to this pushed
        // `navigationDestination` screen — SwiftUI shows only the toolbar items the currently
        // displayed view declares, so "Options avancées" needs to be redeclared here too, or it
        // disappears the moment an author/série search shows its results.
        .toolbar {
            if viewModel.calibreEnabled || viewModel.isAdmin {
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        isPresentingOptionsSheet = true
                    } label: {
                        Label("Options avancées", systemImage: viewModel.hasAdvancedOptionsSelection ? "gearshape.fill" : "gearshape")
                            .labelStyle(.iconOnly)
                            .font(.system(size: 17, weight: .semibold))
                    }
                }
            }
        }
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
        // Same reasoning as `directDownloadConfirmation` above: `directDownloadState` is set by
        // a confirm tap on *this* pushed screen, so the result alert needs to live here too —
        // not just on the NavigationStack's root — or it only appears after popping back.
        .directDownloadResultAlerts(viewModel: viewModel) {
            onCreated?()
            dismiss()
        }
        .directDownloadingOverlay(viewModel)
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
                            if let meta = book.volumeInfo.metaText {
                                Text(meta).font(.caption).foregroundStyle(AppTheme.textTertiary)
                            }
                        }
                    }
                    if let description = book.volumeInfo.description, !description.isEmpty {
                        ExpandableText(text: description)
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

    // MARK: Manual entry

    @ViewBuilder
    private func manualStep(_ viewModel: NewRequestViewModel) -> some View {
        @Bindable var viewModel = viewModel
        Form {
            Section("Livre") {
                TextField("Titre", text: $viewModel.manualTitle)
                TextField("Auteur", text: $viewModel.manualAuthor)

                if !viewModel.manualTitle.trimmingCharacters(in: .whitespaces).isEmpty
                    && !viewModel.manualAuthor.trimmingCharacters(in: .whitespaces).isEmpty {
                    Button {
                        Task { await viewModel.fetchManualMetadata() }
                    } label: {
                        if viewModel.isFetchingManualMetadata {
                            ProgressView().frame(maxWidth: .infinity)
                        } else {
                            Label("Récupérer les métadonnées", systemImage: "sparkle.magnifyingglass")
                        }
                    }
                    .disabled(viewModel.isFetchingManualMetadata)
                }
            }
            .listRowBackground(AppTheme.cardFill)

            if let error = viewModel.manualMetadataError {
                Section {
                    Text(error).foregroundStyle(AppTheme.statusOrange)
                }
                .listRowBackground(AppTheme.cardFill)
            }

            if !viewModel.manualMetadataResults.isEmpty {
                Section("Résultats") {
                    ForEach(viewModel.manualMetadataResults) { book in
                        Button {
                            viewModel.applyManualMetadata(book)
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
                                    Text(book.volumeInfo.title).font(.body.weight(.medium)).foregroundStyle(AppTheme.textPrimary)
                                    Text(book.authorsText).font(.subheadline).foregroundStyle(AppTheme.textSecondary)
                                    if let meta = book.volumeInfo.metaText {
                                        Text(meta).font(.caption).foregroundStyle(AppTheme.textTertiary)
                                    }
                                }
                            }
                        }
                        .buttonStyle(.plain)
                    }
                }
                .listRowBackground(AppTheme.cardFill)
            }

            Section("Détails") {
                TextField("Lien (Amazon, Fnac…)", text: $viewModel.manualLink)
                    .keyboardType(.URL)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                TextField("Date de sortie (ex : 2024 ou 15/06/2024)", text: $viewModel.manualPublishedDate)
                TextField("Description", text: $viewModel.manualDescription, axis: .vertical)
                    .lineLimit(3...6)
            }
            .listRowBackground(AppTheme.cardFill)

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
                        if await viewModel.submitManual() {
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
                .disabled(!viewModel.canSubmitManual)
            }
            .listRowBackground(AppTheme.cardFill)
        }
        .scrollContentBackground(.hidden)
    }
}

private extension View {
    /// Same reasoning as `directDownloadConfirmation` below, but for a plain overlay rather
    /// than a system-presented modal: a `navigationDestination`-pushed screen visually covers
    /// everything in the `NavigationStack`'s root content, including this overlay if it's only
    /// declared there — so it stays invisible while `directDownloadState` flips to `.downloading`
    /// from a pushed screen, until the user pops back. Attach on every screen that can trigger
    /// a direct download, not just the root.
    @ViewBuilder
    func directDownloadingOverlay(_ viewModel: NewRequestViewModel?) -> some View {
        overlay {
            if viewModel?.directDownloadState == .downloading {
                ZStack {
                    Color.black.opacity(0.3).ignoresSafeArea()
                    VStack(spacing: 14) {
                        ProgressView()
                            .controlSize(.large)
                            .tint(AppTheme.brand)
                        VStack(spacing: 4) {
                            Text("Création et téléchargement…")
                                .font(.headline)
                                .foregroundStyle(.primary)
                            Text("Ça peut prendre quelques secondes, merci de patienter.")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .multilineTextAlignment(.center)
                        }
                    }
                    .padding(24)
                    // System material, same as the native "Demande créée" alert right after —
                    // reads as one consistent, familiar look instead of a custom dark card.
                    .background(.regularMaterial, in: .rect(cornerRadius: 20))
                    .padding(40)
                }
            }
        }
    }

    /// Same reasoning as `directDownloadConfirmation` below — attach on every screen that can
    /// set `directDownloadState` (not just the `NewRequestView` root), or the result alert only
    /// appears once the user pops back to the root.
    func directDownloadResultAlerts(viewModel: NewRequestViewModel?, onSuccess: @escaping () -> Void) -> some View {
        self
            .alert(
                "Demande créée",
                isPresented: Binding(
                    get: { if case .succeeded = viewModel?.directDownloadState { return true }; return false },
                    set: { if !$0 { viewModel?.directDownloadState = .idle } }
                )
            ) {
                Button("OK") { onSuccess() }
            } message: {
                if case .succeeded(let title) = viewModel?.directDownloadState {
                    Text("« \(title) » a été créée et téléchargée.")
                }
            }
            .alert(
                "Téléchargement lancé",
                isPresented: Binding(
                    get: { if case .launched = viewModel?.directDownloadState { return true }; return false },
                    set: { if !$0 { viewModel?.directDownloadState = .idle } }
                )
            ) {
                Button("OK") { onSuccess() }
            } message: {
                if case .launched(let title) = viewModel?.directDownloadState {
                    Text("« \(title) » : le torrent a été lancé, le téléchargement se terminera automatiquement en arrière-plan.")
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
    }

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
                            case .prowlarr(let result): await viewModel?.directDownload(result)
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
                        if pendingDirectDownload.wrappedValue?.isAsyncDownload == true {
                            Text("Contourne Google Books : lance un téléchargement torrent au clic, suivi automatique en arrière-plan (pas immédiat), sans étape de relecture.")
                        } else {
                            Text("Contourne Google Books : la demande est créée et le téléchargement lancé immédiatement, sans étape de relecture.")
                        }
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
