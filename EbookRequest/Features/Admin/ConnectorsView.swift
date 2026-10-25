import SwiftUI

struct ConnectorsView: View {
    @Environment(SessionManager.self) private var session
    @State private var viewModel: ConnectorsViewModel?
    @State private var isPresentingRevokeConfirmation = false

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
        .navigationTitle("Connecteurs & réglages")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            if viewModel == nil {
                viewModel = ConnectorsViewModel(client: session.apiClient)
            }
            await viewModel?.load()
        }
    }

    @ViewBuilder
    private func content(_ viewModel: ConnectorsViewModel) -> some View {
        @Bindable var viewModel = viewModel

        Form {
            if let errorMessage = viewModel.errorMessage {
                Section {
                    Text(errorMessage).foregroundStyle(AppTheme.statusRed)
                }
                .listRowBackground(AppTheme.cardFill)
            }

            // Recherche & téléchargement de livres
            valentineSection(viewModel)
            annasArchiveSection(viewModel)
            libgenSection(viewModel)
            fourtouticiSection(viewModel)
            ultimZoneSection(viewModel)
            prowlarrSection(viewModel)
            downloadClientSection(viewModel)

            // Métadonnées & catalogues
            googleBooksSection(viewModel)
            hardcoverSection(viewModel)

            // Découverte
            authorFollowSection(viewModel)
            upcomingReleasesSection(viewModel)

            // Intelligence artificielle
            aiProviderSection(viewModel)

            // Notifications & infrastructure
            apnsSection(viewModel)
            proxySection(viewModel)
            emailProviderSection(viewModel)
            rssSection(viewModel)
            emailSection(viewModel)
            searchCacheSection(viewModel)
        }
        .scrollContentBackground(.hidden)
        .refreshable { await viewModel.load() }
    }

    /// Small inline tag for a connector whose integration just shipped and hasn't been proven
    /// yet across a range of real Prowlarr/download-client setups — currently only Prowlarr.
    private var betaBadge: some View {
        Text("BÊTA")
            .font(.caption2.weight(.bold))
            .foregroundStyle(AppTheme.brand)
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(AppTheme.brand.opacity(0.15), in: .capsule)
    }

    /// Shown next to a section's header when `ConnectorsViewModel.isUnhealthy(_:)` flags that
    /// connector — answers the question an admin tapping through from `AdminHomeView`'s "X
    /// service(s) indisponible(s)" badge otherwise can't: which section is actually the problem.
    @ViewBuilder
    private func errorBadge(_ viewModel: ConnectorsViewModel, entryName: String) -> some View {
        if viewModel.isUnhealthy(entryName) {
            Label("Indisponible", systemImage: "exclamationmark.triangle.fill")
                .font(.caption2.weight(.bold))
                .foregroundStyle(AppTheme.statusRed)
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .background(AppTheme.statusRed.opacity(0.15), in: .capsule)
        }
    }

    @ViewBuilder
    private func valentineSection(_ viewModel: ConnectorsViewModel) -> some View {
        @Bindable var viewModel = viewModel

        Section {
            Toggle("Activé", isOn: $viewModel.valentineEnabled)
                .tint(AppTheme.brand)
            TextField("URL", text: $viewModel.valentineURL)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .keyboardType(.URL)
            TextField("Identifiant", text: $viewModel.valentineUsername)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
            SecureField("Mot de passe", text: $viewModel.valentinePassword)

            Stepper("Intervalle du cron : \(viewModel.valentineCronInterval) h", value: $viewModel.valentineCronInterval, in: 1...48)
            Toggle("Replier sur le compte admin", isOn: $viewModel.valentineFallbackToAdmin)
                .tint(AppTheme.brand)

            if let nextScan = viewModel.valentineNextScan {
                LabeledContent("Prochain scan", value: nextScan.formatted(date: .abbreviated, time: .shortened))
            }

            if let testResult = viewModel.valentineTestResult {
                Label(testResult, systemImage: "checkmark.circle.fill").font(.caption).foregroundStyle(AppTheme.statusGreen)
            }

            HStack {
                Button("Tester la connexion") {
                    Task { await viewModel.testValentine() }
                }
                .tint(AppTheme.brand)
                .disabled(viewModel.isTestingValentine || viewModel.valentineUsername.isEmpty || viewModel.valentinePassword.isEmpty)

                Spacer()

                Button("Enregistrer") {
                    Task { await viewModel.saveValentine() }
                }
                .buttonStyle(.borderedProminent)
                .tint(AppTheme.brand)
                .disabled(viewModel.isSavingValentine)
            }
            if viewModel.isTestingValentine || viewModel.isSavingValentine {
                ProgressView().tint(AppTheme.brand).frame(maxWidth: .infinity)
            }
            if let error = viewModel.valentineErrorMessage {
                Text(error).font(.caption).foregroundStyle(AppTheme.statusRed)
            }
        } header: {
            HStack(spacing: 6) {
                Text("Valentine")
                errorBadge(viewModel, entryName: "Valentine")
            }
        } footer: {
            Text("Connecteur premium avec identifiants, téléchargement automatique via cron.")
        }
        .listRowBackground(AppTheme.cardFill)
    }

    @ViewBuilder
    private func annasArchiveSection(_ viewModel: ConnectorsViewModel) -> some View {
        @Bindable var viewModel = viewModel

        Section {
            Toggle("Activé", isOn: $viewModel.annasEnabled)
                .tint(AppTheme.brand)
            TextField("URL du miroir", text: $viewModel.annasURL)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .keyboardType(.URL)
            TextField("Langue (optionnel)", text: $viewModel.annasLang)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
            SecureField(viewModel.annasHasApiKey ? "Clé API membre enregistrée" : "Clé API membre (facultatif)", text: $viewModel.annasApiKey)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()

            if let pingResult = viewModel.annasPingResult {
                Label(
                    pingResult ? "Accessible" : "Inaccessible",
                    systemImage: pingResult ? "checkmark.circle.fill" : "xmark.circle.fill"
                )
                .font(.caption)
                .foregroundStyle(pingResult ? AppTheme.statusGreen : AppTheme.statusRed)
            }

            HStack {
                Button("Tester l'accès") {
                    Task { await viewModel.pingAnnasArchive() }
                }
                .tint(AppTheme.brand)
                .disabled(viewModel.isPingingAnnas)

                Spacer()

                Button("Enregistrer") {
                    Task { await viewModel.saveAnnasArchive() }
                }
                .buttonStyle(.borderedProminent)
                .tint(AppTheme.brand)
                .disabled(viewModel.isSavingAnnas)
            }
            if viewModel.isPingingAnnas || viewModel.isSavingAnnas {
                ProgressView().tint(AppTheme.brand).frame(maxWidth: .infinity)
            }
            if let error = viewModel.annasErrorMessage {
                Text(error).font(.caption).foregroundStyle(AppTheme.statusRed)
            }
        } header: {
            HStack(spacing: 6) {
                Text("Anna's Archive")
                errorBadge(viewModel, entryName: "Anna's Archive")
            }
        } footer: {
            Text("Accès via FlareSolverr, aucun identifiant requis. Pour un compte membre payant (Brilliant Bookworm ou plus, trouvable sur « Mon compte » du site), la clé API permet un téléchargement direct plus fiable que l'habituel, mais ne débloque pas la recherche : elle reste bloquée par leur protection anti-bot quel que soit l'abonnement.")
        }
        .listRowBackground(AppTheme.cardFill)
    }

    @ViewBuilder
    private func libgenSection(_ viewModel: ConnectorsViewModel) -> some View {
        @Bindable var viewModel = viewModel

        Section {
            Toggle("Activé", isOn: $viewModel.libgenEnabled)
                .tint(AppTheme.brand)
            TextField("URL du miroir", text: $viewModel.libgenURL)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .keyboardType(.URL)

            if let pingResult = viewModel.libgenPingResult {
                Label(
                    pingResult ? "Accessible" : "Inaccessible",
                    systemImage: pingResult ? "checkmark.circle.fill" : "xmark.circle.fill"
                )
                .font(.caption)
                .foregroundStyle(pingResult ? AppTheme.statusGreen : AppTheme.statusRed)
            }

            HStack {
                Button("Tester l'accès") {
                    Task { await viewModel.pingLibgen() }
                }
                .tint(AppTheme.brand)
                .disabled(viewModel.isPingingLibgen)

                Spacer()

                Button("Enregistrer") {
                    Task { await viewModel.saveLibgen() }
                }
                .buttonStyle(.borderedProminent)
                .tint(AppTheme.brand)
                .disabled(viewModel.isSavingLibgen)
            }
            if viewModel.isPingingLibgen || viewModel.isSavingLibgen {
                ProgressView().tint(AppTheme.brand).frame(maxWidth: .infinity)
            }
            if let error = viewModel.libgenErrorMessage {
                Text(error).font(.caption).foregroundStyle(AppTheme.statusRed)
            }
        } header: {
            HStack(spacing: 6) {
                Text("LibGen")
                errorBadge(viewModel, entryName: "LibGen")
            }
        } footer: {
            Text("Repli quand Anna's Archive est inaccessible (protection anti-bot), aucun identifiant requis. Couvre les romans et ouvrages, pas la BD ni les comics.")
        }
        .listRowBackground(AppTheme.cardFill)
    }

    private func authorFollowSection(_ viewModel: ConnectorsViewModel) -> some View {
        @Bindable var viewModel = viewModel

        return Section {
            Toggle("Activé", isOn: $viewModel.authorFollowEnabled)
                .tint(AppTheme.brand)
            LabeledContent("Max. auteurs suivis / utilisateur") {
                TextField("50", text: $viewModel.authorFollowMaxPerUserText)
                    .keyboardType(.numberPad)
                    .multilineTextAlignment(.trailing)
            }
            .foregroundStyle(AppTheme.textPrimary)

            Button("Enregistrer") {
                Task { await viewModel.saveAuthorFollow() }
            }
            .buttonStyle(.borderedProminent)
            .tint(AppTheme.brand)
            .disabled(viewModel.isSavingAuthorFollow)
            if viewModel.isSavingAuthorFollow {
                ProgressView().tint(AppTheme.brand).frame(maxWidth: .infinity)
            }
            if let error = viewModel.authorFollowErrorMessage {
                Text(error).font(.caption).foregroundStyle(AppTheme.statusRed)
            }
        } header: {
            Text("Suivi d'auteurs")
        } footer: {
            Text("Autorise les utilisateurs à suivre des auteurs pour être notifiés de leurs nouvelles sorties. -1 = illimité.")
        }
        .listRowBackground(AppTheme.cardFill)
    }

    private func upcomingReleasesSection(_ viewModel: ConnectorsViewModel) -> some View {
        @Bindable var viewModel = viewModel

        return Section {
            Toggle("Activé", isOn: $viewModel.upcomingReleasesEnabled)
                .tint(AppTheme.brand)
            Picker("Langue Hardcover", selection: $viewModel.upcomingReleasesHardcoverLanguage) {
                Text("Toutes langues").tag("all")
                Text("Français").tag("fr")
                Text("Anglais").tag("en")
            }
            .foregroundStyle(AppTheme.textPrimary)

            Button("Enregistrer") {
                Task { await viewModel.saveUpcomingReleases() }
            }
            .buttonStyle(.borderedProminent)
            .tint(AppTheme.brand)
            .disabled(viewModel.isSavingUpcomingReleases)
            if viewModel.isSavingUpcomingReleases {
                ProgressView().tint(AppTheme.brand).frame(maxWidth: .infinity)
            }
            if let error = viewModel.upcomingReleasesErrorMessage {
                Text(error).font(.caption).foregroundStyle(AppTheme.statusRed)
            }
        } header: {
            HStack(spacing: 6) {
                Text("Prochaines sorties")
                errorBadge(viewModel, entryName: "BnF Nouveautés Éditeurs")
            }
        } footer: {
            Text("La BnF n'a pas de filtre de langue (catalogue déjà francophone) — ce réglage ne filtre que la source Hardcover.")
        }
        .listRowBackground(AppTheme.cardFill)
    }

    @ViewBuilder
    private func fourtouticiSection(_ viewModel: ConnectorsViewModel) -> some View {
        @Bindable var viewModel = viewModel

        Section {
            Toggle("Activé", isOn: $viewModel.fourtouticiEnabled)
                .tint(AppTheme.brand)
            TextField("URL du miroir", text: $viewModel.fourtouticiURL)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .keyboardType(.URL)

            if let pingResult = viewModel.fourtouticiPingResult {
                Label(
                    pingResult ? "Accessible" : "Inaccessible",
                    systemImage: pingResult ? "checkmark.circle.fill" : "xmark.circle.fill"
                )
                .font(.caption)
                .foregroundStyle(pingResult ? AppTheme.statusGreen : AppTheme.statusRed)
            }

            HStack {
                Button("Tester l'accès") {
                    Task { await viewModel.pingFourtoutici() }
                }
                .tint(AppTheme.brand)
                .disabled(viewModel.isPingingFourtoutici)

                Spacer()

                Button("Enregistrer") {
                    Task { await viewModel.saveFourtoutici() }
                }
                .buttonStyle(.borderedProminent)
                .tint(AppTheme.brand)
                .disabled(viewModel.isSavingFourtoutici)
            }
            if viewModel.isPingingFourtoutici || viewModel.isSavingFourtoutici {
                ProgressView().tint(AppTheme.brand).frame(maxWidth: .infinity)
            }
            if let error = viewModel.fourtouticiErrorMessage {
                Text(error).font(.caption).foregroundStyle(AppTheme.statusRed)
            }
        } header: {
            HStack(spacing: 6) {
                Text("Fourtoutici")
                errorBadge(viewModel, entryName: "Fourtoutici")
            }
        } footer: {
            Text("Bibliothèque communautaire, API native, aucun identifiant requis. Le domaine change parfois au gré des blocages DNS des fournisseurs d'accès.")
        }
        .listRowBackground(AppTheme.cardFill)
    }

    @ViewBuilder
    private func ultimZoneSection(_ viewModel: ConnectorsViewModel) -> some View {
        @Bindable var viewModel = viewModel

        Section {
            Toggle("Activé", isOn: $viewModel.ultimZoneEnabled)
                .tint(AppTheme.brand)
            TextField("URL", text: $viewModel.ultimZoneURL)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .keyboardType(.URL)
            SecureField(viewModel.ultimZoneHasPhpsessid ? "PHPSESSID enregistré" : "PHPSESSID", text: $viewModel.ultimZonePhpsessid)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
            SecureField(viewModel.ultimZoneHasFluxCookie ? "flux_cookie enregistré" : "__Host-flux_cookie", text: $viewModel.ultimZoneFluxCookie)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()

            if let pingResult = viewModel.ultimZonePingResult {
                Label(
                    pingResult ? "Session valide" : "Session invalide ou expirée",
                    systemImage: pingResult ? "checkmark.circle.fill" : "xmark.circle.fill"
                )
                .font(.caption)
                .foregroundStyle(pingResult ? AppTheme.statusGreen : AppTheme.statusRed)
            }

            HStack {
                Button("Tester la session") {
                    Task { await viewModel.pingUltimZone() }
                }
                .tint(AppTheme.brand)
                .disabled(viewModel.isPingingUltimZone)

                Spacer()

                Button("Enregistrer") {
                    Task { await viewModel.saveUltimZone() }
                }
                .buttonStyle(.borderedProminent)
                .tint(AppTheme.brand)
                .disabled(viewModel.isSavingUltimZone)
            }
            if viewModel.isPingingUltimZone || viewModel.isSavingUltimZone {
                ProgressView().tint(AppTheme.brand).frame(maxWidth: .infinity)
            }
            if let error = viewModel.ultimZoneErrorMessage {
                Text(error).font(.caption).foregroundStyle(AppTheme.statusRed)
            }
        } header: {
            HStack(spacing: 6) {
                Text("Ultim-Zone")
                errorBadge(viewModel, entryName: "Ultim-Zone")
            }
        } footer: {
            Text("Forum listant des liens vers des hébergeurs tiers (BD, Comics, Mangas, Romans, Livres), recherche uniquement, pas de téléchargement automatique : ouvrez le topic pour récupérer le lien vous-même. Le PHPSESSID et le __Host-flux_cookie se récupèrent depuis les cookies de votre navigateur, une fois connecté au forum. Comme le site n'autorise pas de connexion automatisée, une session expirée doit être renouvelée à la main, vous serez alerté par email/notification le cas échéant.")
        }
        .listRowBackground(AppTheme.cardFill)
    }

    @ViewBuilder
    private func prowlarrSection(_ viewModel: ConnectorsViewModel) -> some View {
        @Bindable var viewModel = viewModel

        Section {
            Toggle("Activé", isOn: $viewModel.prowlarrEnabled)
                .tint(AppTheme.brand)
            TextField("URL (ex. http://prowlarr:9696)", text: $viewModel.prowlarrURL)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .keyboardType(.URL)
            SecureField(viewModel.prowlarrHasApiKey ? "Clé API enregistrée" : "Clé API", text: $viewModel.prowlarrApiKey)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()

            if let pingResult = viewModel.prowlarrPingResult {
                Label(
                    pingResult ? "Connecté\(viewModel.prowlarrPingVersion.map { " (v\($0))" } ?? "")" : "Connexion impossible",
                    systemImage: pingResult ? "checkmark.circle.fill" : "xmark.circle.fill"
                )
                .font(.caption)
                .foregroundStyle(pingResult ? AppTheme.statusGreen : AppTheme.statusRed)
            }

            HStack {
                Button("Tester la connexion") {
                    Task { await viewModel.pingProwlarr() }
                }
                .tint(AppTheme.brand)
                .disabled(viewModel.isPingingProwlarr)

                Spacer()

                Button("Enregistrer") {
                    Task { await viewModel.saveProwlarr() }
                }
                .buttonStyle(.borderedProminent)
                .tint(AppTheme.brand)
                .disabled(viewModel.isSavingProwlarr)
            }
            if viewModel.isPingingProwlarr || viewModel.isSavingProwlarr {
                ProgressView().tint(AppTheme.brand).frame(maxWidth: .infinity)
            }
            if let error = viewModel.prowlarrErrorMessage {
                Text(error).font(.caption).foregroundStyle(AppTheme.statusRed)
            }

            if viewModel.prowlarrEnabled && viewModel.prowlarrHasApiKey {
                NavigationLink("Indexeurs") {
                    ProwlarrIndexersView(viewModel: viewModel)
                }
            }
        } header: {
            HStack(spacing: 6) {
                Text("Prowlarr")
                betaBadge
                errorBadge(viewModel, entryName: "Prowlarr")
            }
        } footer: {
            Text("Agrégateur d'indexeurs torrent/NZB (API native, clé API trouvée dans Prowlarr > Settings > General). Active une source de recherche directe « Prowlarr » pour tous les utilisateurs, avec téléchargement automatique réel (asynchrone : le fichier arrive plus tard, voir le client de téléchargement ci-dessous). Intégration récente : signalez tout comportement inattendu.")
        }
        .listRowBackground(AppTheme.cardFill)
    }

    @ViewBuilder
    private func downloadClientSection(_ viewModel: ConnectorsViewModel) -> some View {
        @Bindable var viewModel = viewModel

        Section {
            if viewModel.prowlarrEnabled && viewModel.prowlarrHasApiKey {
                Menu {
                    if viewModel.prowlarrDownloadClients.isEmpty {
                        Text(viewModel.isLoadingProwlarrDownloadClients ? "Chargement…" : "Aucun client trouvé dans Prowlarr")
                    } else {
                        ForEach(viewModel.prowlarrDownloadClients) { client in
                            Button(client.name) {
                                viewModel.applySuggestedDownloadClient(client)
                            }
                            .disabled(client.suggestedType == nil)
                        }
                    }
                } label: {
                    Label("Préremplir depuis Prowlarr", systemImage: "arrow.down.doc")
                }
                .task { await viewModel.loadProwlarrDownloadClients() }
                if let error = viewModel.prowlarrDownloadClientsErrorMessage {
                    Text(error).font(.caption).foregroundStyle(AppTheme.statusRed)
                }
            }

            Picker("Client", selection: $viewModel.downloadClientType) {
                ForEach(DownloadClientConfig.ClientType.allCases) { type in
                    Text(type.displayName).tag(type)
                }
            }
            TextField("URL (ex. http://qbittorrent:8080)", text: $viewModel.downloadClientURL)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .keyboardType(.URL)
            TextField("Utilisateur", text: $viewModel.downloadClientUsername)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
            SecureField(viewModel.downloadClientHasPassword ? "Mot de passe enregistré" : "Mot de passe", text: $viewModel.downloadClientPassword)

            Picker("Récupération du fichier", selection: $viewModel.fileAccessMode) {
                ForEach(DownloadClientConfig.FileAccessMode.allCases) { mode in
                    Text(mode.displayName).tag(mode)
                }
            }
            if viewModel.fileAccessMode == .local {
                TextField("Chemin local (ex. /downloads/prowlarr)", text: $viewModel.fileAccessLocalPath)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
            } else {
                TextField("URL WebDAV", text: $viewModel.fileAccessWebdavUrl)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .keyboardType(.URL)
                TextField("Utilisateur WebDAV", text: $viewModel.fileAccessWebdavUsername)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                SecureField(viewModel.fileAccessWebdavHasPassword ? "Mot de passe WebDAV enregistré" : "Mot de passe WebDAV", text: $viewModel.fileAccessWebdavPassword)
                TextField("Chemin de base WebDAV", text: $viewModel.fileAccessWebdavBasePath)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
            }

            if let result = viewModel.downloadClientTestResult {
                Label(result, systemImage: "checkmark.circle.fill")
                    .font(.caption)
                    .foregroundStyle(AppTheme.statusGreen)
            }

            HStack {
                Button("Tester la connexion") {
                    Task { await viewModel.testDownloadClient() }
                }
                .tint(AppTheme.brand)
                .disabled(viewModel.isTestingDownloadClient)

                Spacer()

                Button("Enregistrer") {
                    Task { await viewModel.saveDownloadClient() }
                }
                .buttonStyle(.borderedProminent)
                .tint(AppTheme.brand)
                .disabled(viewModel.isSavingDownloadClient)
            }
            if viewModel.isTestingDownloadClient || viewModel.isSavingDownloadClient {
                ProgressView().tint(AppTheme.brand).frame(maxWidth: .infinity)
            }
            if let error = viewModel.downloadClientErrorMessage {
                Text(error).font(.caption).foregroundStyle(AppTheme.statusRed)
            }
        } header: {
            HStack(spacing: 6) {
                Text("Client de téléchargement")
                errorBadge(viewModel, entryName: "Client de téléchargement")
            }
        } footer: {
            Text("Connexion directe au client torrent, distincte de ce que Prowlarr en connaît (son API ne renvoie jamais le mot de passe) : nécessaire pour suivre l'état des téléchargements Prowlarr et récupérer le fichier une fois terminé, soit via un volume Docker partagé, soit via WebDAV si le client tourne sur une autre machine.")
        }
        .listRowBackground(AppTheme.cardFill)
    }

    @ViewBuilder
    private func googleBooksSection(_ viewModel: ConnectorsViewModel) -> some View {
        @Bindable var viewModel = viewModel

        Section {
            Toggle("Activé", isOn: $viewModel.googleBooksEnabled)
                .tint(AppTheme.brand)
            SecureField(viewModel.googleBooksHasApiKey ? "Clé enregistrée" : "Clé API", text: $viewModel.googleBooksApiKey)

            if let result = viewModel.googleBooksTestResult {
                Label(result, systemImage: "checkmark.circle.fill").font(.caption).foregroundStyle(AppTheme.statusGreen)
            }

            HStack {
                Button("Tester") { Task { await viewModel.testGoogleBooks() } }
                    .tint(AppTheme.brand)
                    .disabled(viewModel.isTestingGoogleBooks || viewModel.googleBooksApiKey.isEmpty)
                Spacer()
                Button("Enregistrer") { Task { await viewModel.saveGoogleBooks() } }
                    .buttonStyle(.borderedProminent)
                    .tint(AppTheme.brand)
                    .disabled(viewModel.isSavingGoogleBooks)
            }
            if viewModel.isTestingGoogleBooks || viewModel.isSavingGoogleBooks {
                ProgressView().tint(AppTheme.brand).frame(maxWidth: .infinity)
            }
            if let error = viewModel.googleBooksErrorMessage {
                Text(error).font(.caption).foregroundStyle(AppTheme.statusRed)
            }
        } header: {
            HStack(spacing: 6) {
                Text("Google Books")
                errorBadge(viewModel, entryName: "Google Books")
            }
        } footer: {
            Text("Source principale de recherche de métadonnées.")
        }
        .listRowBackground(AppTheme.cardFill)
    }

    @ViewBuilder
    private func hardcoverSection(_ viewModel: ConnectorsViewModel) -> some View {
        @Bindable var viewModel = viewModel

        Section {
            Toggle("Activé", isOn: $viewModel.hardcoverEnabled)
                .tint(AppTheme.brand)
            SecureField(viewModel.hardcoverHasApiKey ? "Clé enregistrée" : "Clé API", text: $viewModel.hardcoverApiKey)

            if let result = viewModel.hardcoverTestResult {
                Label(result, systemImage: "checkmark.circle.fill").font(.caption).foregroundStyle(AppTheme.statusGreen)
            }

            HStack {
                Button("Tester") { Task { await viewModel.testHardcover() } }
                    .tint(AppTheme.brand)
                    .disabled(viewModel.isTestingHardcover || viewModel.hardcoverApiKey.isEmpty)
                Spacer()
                Button("Enregistrer") { Task { await viewModel.saveHardcover() } }
                    .buttonStyle(.borderedProminent)
                    .tint(AppTheme.brand)
                    .disabled(viewModel.isSavingHardcover)
            }
            if viewModel.isTestingHardcover || viewModel.isSavingHardcover {
                ProgressView().tint(AppTheme.brand).frame(maxWidth: .infinity)
            }
            if let error = viewModel.hardcoverErrorMessage {
                Text(error).font(.caption).foregroundStyle(AppTheme.statusRed)
            }
        } header: {
            HStack(spacing: 6) {
                Text("Hardcover")
                errorBadge(viewModel, entryName: "Hardcover")
            }
        } footer: {
            Text("Source de repli si Google Books ne trouve rien.")
        }
        .listRowBackground(AppTheme.cardFill)
    }

    @ViewBuilder
    private func apnsSection(_ viewModel: ConnectorsViewModel) -> some View {
        @Bindable var viewModel = viewModel

        Section {
            Toggle("Activé", isOn: $viewModel.apnsEnabled)
                .tint(AppTheme.brand)
            Picker("Mode", selection: $viewModel.apnsMode) {
                ForEach(APNsConfig.Mode.allCases) { mode in
                    Text(mode.displayName).tag(mode)
                }
            }

            if viewModel.apnsMode == .direct {
                SecureField(viewModel.apnsHasApiKey ? "Clé .p8 enregistrée" : "Contenu de la clé .p8", text: $viewModel.apnsApiKey)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                TextField("Key ID", text: $viewModel.apnsKeyId)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                TextField("Team ID", text: $viewModel.apnsTeamId)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                TextField("Bundle ID", text: $viewModel.apnsBundleId)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                Toggle("Environnement production", isOn: $viewModel.apnsProduction)
                    .tint(AppTheme.brand)
            } else {
                TextField("URL du relais", text: $viewModel.apnsRelayUrl)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .keyboardType(.URL)
                SecureField(viewModel.apnsHasRelayToken ? "Token enregistré" : "Token du relais", text: $viewModel.apnsRelayToken)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()

                HStack {
                    Button {
                        Task { await viewModel.requestRelayAccess() }
                    } label: {
                        if viewModel.isRequestingRelayAccess {
                            ProgressView().tint(AppTheme.brand)
                        } else {
                            Text("Demander l'accès au relais")
                        }
                    }
                    .tint(AppTheme.brand)
                    .disabled(viewModel.isRequestingRelayAccess || viewModel.apnsRelayUrl.trimmingCharacters(in: .whitespaces).isEmpty)
                    Spacer()
                }
                if let message = viewModel.relayRequestMessage {
                    Text(message).font(.caption).foregroundStyle(AppTheme.statusGreen)
                }
                if let error = viewModel.relayErrorMessage {
                    Text(error).font(.caption).foregroundStyle(AppTheme.statusRed)
                }

                if viewModel.relayStatus != nil || viewModel.apnsHasRelayToken {
                    let status = viewModel.relayStatus
                    HStack(spacing: 8) {
                        Image(systemName: status == .active ? "checkmark.seal.fill" : "clock.badge.questionmark")
                            .foregroundStyle(status == .active ? AppTheme.statusGreen : AppTheme.textSecondary)
                        Text(status == .active ? "Actif sur le relais" : status == .pending ? "En attente d'approbation" : "Statut inconnu")
                            .font(.subheadline)
                            .foregroundStyle(AppTheme.textPrimary)
                        Spacer()
                        if viewModel.isCheckingRelayStatus {
                            ProgressView().tint(AppTheme.brand)
                        } else {
                            Button("Vérifier") { Task { await viewModel.checkRelayStatus() } }
                                .tint(AppTheme.brand)
                        }
                    }
                    .padding(.vertical, 4)

                    Button("Révoquer mon accès", role: .destructive) {
                        isPresentingRevokeConfirmation = true
                    }
                    .font(.caption)
                    .disabled(viewModel.isCheckingRelayStatus)
                    .confirmationDialog(
                        "Révoquer l'accès au relais ?",
                        isPresented: $isPresentingRevokeConfirmation,
                        titleVisibility: .visible
                    ) {
                        Button("Révoquer", role: .destructive) {
                            Task { await viewModel.revokeRelayAccess() }
                        }
                    } message: {
                        Text("Cette instance ne recevra plus de notifications push via ce relais. Il faudra refaire une demande d'accès pour en profiter à nouveau.")
                    }
                }
            }

            HStack {
                Spacer()
                Button("Enregistrer") { Task { await viewModel.saveAPNs() } }
                    .buttonStyle(.borderedProminent)
                    .tint(AppTheme.brand)
                    .disabled(viewModel.isSavingAPNs)
            }
            if viewModel.isSavingAPNs {
                ProgressView().tint(AppTheme.brand).frame(maxWidth: .infinity)
            }
            if let error = viewModel.apnsErrorMessage {
                Text(error).font(.caption).foregroundStyle(AppTheme.statusRed)
            }
        } header: {
            Text("Notifications push natives (APNs)")
        } footer: {
            Text(viewModel.apnsMode == .direct
                ? "Nécessite une clé APNs (.p8) de votre compte développeur Apple, avec le droit Push Notifications."
                : "Utilise un relais externe qui détient sa propre clé APNs, pour ne jamais avoir à en configurer une vous-même.")
        }
        .listRowBackground(AppTheme.cardFill)
    }

    @ViewBuilder
    private func aiProviderSection(_ viewModel: ConnectorsViewModel) -> some View {
        @Bindable var viewModel = viewModel

        Section {
            Toggle("Activé", isOn: $viewModel.aiEnabled)
                .tint(AppTheme.brand)
            Picker("Fournisseur", selection: $viewModel.aiProvider) {
                ForEach(AIProviderConfig.Provider.allCases) { provider in
                    Text(provider.displayName).tag(provider)
                }
            }
            TextField("Modèle", text: $viewModel.aiModel)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
            if viewModel.aiProvider != .ollama {
                HStack {
                    Button {
                        Task { await viewModel.loadAIModels() }
                    } label: {
                        Text(viewModel.aiAvailableModels.isEmpty ? "Charger les modèles disponibles" : "Recharger la liste")
                    }
                    .tint(AppTheme.brand)
                    .disabled(viewModel.isLoadingAIModels || (!viewModel.aiHasApiKey && viewModel.aiApiKey.isEmpty))
                    Spacer()
                    if viewModel.isLoadingAIModels {
                        ProgressView().tint(AppTheme.brand)
                    } else if !viewModel.aiAvailableModels.isEmpty {
                        Menu("Choisir") {
                            ForEach(viewModel.aiAvailableModels, id: \.self) { model in
                                Button(model) { viewModel.aiModel = model }
                            }
                        }
                    }
                }
                if let error = viewModel.aiModelsError {
                    Text(error).font(.caption).foregroundStyle(AppTheme.statusRed)
                }
            }
            if viewModel.aiProvider == .ollama {
                TextField("URL Ollama", text: $viewModel.aiURL)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .keyboardType(.URL)
            } else {
                SecureField(viewModel.aiHasApiKey ? "Clé enregistrée" : "Clé API", text: $viewModel.aiApiKey)
            }

            Toggle("Bestsellers générés chaque mois", isOn: $viewModel.aiBestsellerAutoGenerate)
                .tint(AppTheme.brand)
            Toggle("Recommandations rafraîchies chaque semaine", isOn: $viewModel.aiRecommendationsAutoRefresh)
                .tint(AppTheme.brand)

            if let result = viewModel.aiTestResult {
                Label(result, systemImage: "checkmark.circle.fill").font(.caption).foregroundStyle(AppTheme.statusGreen)
            }

            HStack {
                Button("Tester") { Task { await viewModel.testAIProvider() } }
                    .tint(AppTheme.brand)
                    .disabled(viewModel.isTestingAI)
                Spacer()
                Button("Enregistrer") { Task { await viewModel.saveAIProvider() } }
                    .buttonStyle(.borderedProminent)
                    .tint(AppTheme.brand)
                    .disabled(viewModel.isSavingAI)
            }
            if viewModel.isTestingAI || viewModel.isSavingAI {
                ProgressView().tint(AppTheme.brand).frame(maxWidth: .infinity)
            }
            if let error = viewModel.aiErrorMessage {
                Text(error).font(.caption).foregroundStyle(AppTheme.statusRed)
            }
        } header: {
            HStack(spacing: 6) {
                Text("Fournisseur IA")
                errorBadge(viewModel, entryName: "IA")
            }
        } footer: {
            Text("Alimente les recommandations personnalisées.")
        }
        .listRowBackground(AppTheme.cardFill)
    }

    @ViewBuilder
    private func proxySection(_ viewModel: ConnectorsViewModel) -> some View {
        @Bindable var viewModel = viewModel

        Section {
            Toggle("Activé", isOn: $viewModel.proxyEnabled)
                .tint(AppTheme.brand)
            Picker("Mode", selection: $viewModel.proxyMode) {
                Text("Par défaut").tag("default")
                Text("Repli uniquement").tag("fallback")
            }
            TextField("URL du proxy", text: $viewModel.proxyURL)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .keyboardType(.URL)
            TextField("Identifiant (optionnel)", text: $viewModel.proxyUsername)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
            SecureField(viewModel.proxyHasPassword ? "Mot de passe enregistré" : "Mot de passe", text: $viewModel.proxyPassword)

            if let result = viewModel.proxyTestResult {
                Label(result, systemImage: "checkmark.circle.fill").font(.caption).foregroundStyle(AppTheme.statusGreen)
            }

            HStack {
                Button("Tester") { Task { await viewModel.testProxy() } }
                    .tint(AppTheme.brand)
                    .disabled(viewModel.isTestingProxy || viewModel.proxyURL.isEmpty)
                Spacer()
                Button("Enregistrer") { Task { await viewModel.saveProxy() } }
                    .buttonStyle(.borderedProminent)
                    .tint(AppTheme.brand)
                    .disabled(viewModel.isSavingProxy)
            }
            if viewModel.isTestingProxy || viewModel.isSavingProxy {
                ProgressView().tint(AppTheme.brand).frame(maxWidth: .infinity)
            }
            if let error = viewModel.proxyErrorMessage {
                Text(error).font(.caption).foregroundStyle(AppTheme.statusRed)
            }
        } header: {
            HStack(spacing: 6) {
                Text("Proxy sortant")
                errorBadge(viewModel, entryName: "Proxy")
            }
        } footer: {
            Text("Utilisé pour joindre Google Books et les autres sources externes.")
        }
        .listRowBackground(AppTheme.cardFill)
    }

    @ViewBuilder
    private func emailProviderSection(_ viewModel: ConnectorsViewModel) -> some View {
        @Bindable var viewModel = viewModel

        Section {
            Toggle("Activé", isOn: $viewModel.emailProviderEnabled)
                .tint(AppTheme.brand)
            Picker("Fournisseur", selection: $viewModel.emailProvider) {
                ForEach(EmailProviderConfig.Provider.allCases) { provider in
                    Text(provider.displayName).tag(provider)
                }
            }

            if viewModel.emailProvider == .smtp {
                TextField("Hôte SMTP", text: $viewModel.smtpHost)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                Stepper("Port : \(viewModel.smtpPort)", value: $viewModel.smtpPort, in: 1...65535)
                Toggle("Connexion sécurisée (TLS)", isOn: $viewModel.smtpSecure)
                    .tint(AppTheme.brand)
                TextField("Identifiant", text: $viewModel.emailProviderUsername)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
            }
            SecureField(viewModel.emailProviderHasApiKey ? "Clé/mot de passe enregistré" : (viewModel.emailProvider == .resend ? "Clé API Resend" : "Mot de passe SMTP"), text: $viewModel.emailProviderApiKey)

            if viewModel.emailProvider == .resend {
                SecureField(viewModel.resendWebhookHasSecret ? "Secret webhook enregistré" : "Secret webhook Resend (facultatif)", text: $viewModel.resendWebhookSecret)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
            }

            TextField("Adresse d'expédition", text: $viewModel.fromAddress)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .keyboardType(.emailAddress)
            TextField("Nom d'expéditeur", text: $viewModel.fromName)

            TextField("Envoyer un test à…", text: $viewModel.testEmailRecipient)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .keyboardType(.emailAddress)

            if let result = viewModel.emailProviderTestResult {
                Label(result, systemImage: "checkmark.circle.fill").font(.caption).foregroundStyle(AppTheme.statusGreen)
            }

            HStack {
                Button("Tester") { Task { await viewModel.testEmailProvider() } }
                    .tint(AppTheme.brand)
                    .disabled(viewModel.isTestingEmailProvider || viewModel.testEmailRecipient.isEmpty)
                Spacer()
                Button("Enregistrer") { Task { await viewModel.saveEmailProvider() } }
                    .buttonStyle(.borderedProminent)
                    .tint(AppTheme.brand)
                    .disabled(viewModel.isSavingEmailProvider)
            }
            if viewModel.isTestingEmailProvider || viewModel.isSavingEmailProvider {
                ProgressView().tint(AppTheme.brand).frame(maxWidth: .infinity)
            }
            if let error = viewModel.emailProviderErrorMessage {
                Text(error).font(.caption).foregroundStyle(AppTheme.statusRed)
            }
        } header: {
            HStack(spacing: 6) {
                Text("Fournisseur email (SMTP/Resend)")
                errorBadge(viewModel, entryName: "Fournisseur email")
            }
        } footer: {
            Text("Configuration d'envoi, distincte des préférences de notification ci-dessous. Le secret webhook Resend sert uniquement à vérifier les notifications de statut d'envoi (SVIX), pas obligatoire au fonctionnement de base.")
        }
        .listRowBackground(AppTheme.cardFill)
    }

    @ViewBuilder
    private func rssSection(_ viewModel: ConnectorsViewModel) -> some View {
        @Bindable var viewModel = viewModel

        Section {
            Toggle("Activé", isOn: $viewModel.rssEnabled)
                .tint(AppTheme.brand)
            TextField("URL du flux", text: $viewModel.rssURL)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .keyboardType(.URL)

            Button("Enregistrer") { Task { await viewModel.saveRSS() } }
                .buttonStyle(.borderedProminent)
                .tint(AppTheme.brand)
                .disabled(viewModel.isSavingRSS)
            if viewModel.isSavingRSS {
                ProgressView().tint(AppTheme.brand).frame(maxWidth: .infinity)
            }
            if let error = viewModel.rssErrorMessage {
                Text(error).font(.caption).foregroundStyle(AppTheme.statusRed)
            }
        } header: {
            HStack(spacing: 6) {
                Text("Flux RSS")
                errorBadge(viewModel, entryName: "Flux RSS")
            }
        } footer: {
            Text("Source de découverte supplémentaire.")
        }
        .listRowBackground(AppTheme.cardFill)
    }

    @ViewBuilder
    private func searchCacheSection(_ viewModel: ConnectorsViewModel) -> some View {
        Section {
            if let cleared = viewModel.searchCacheClearedCount {
                Text("\(cleared) entrée(s) vidée(s).")
                    .font(.caption)
                    .foregroundStyle(AppTheme.statusGreen)
            }
            Button("Vider le cache de recherche") {
                Task { await viewModel.clearSearchCache() }
            }
            .tint(AppTheme.statusRed)
            .disabled(viewModel.isClearingSearchCache)
            if viewModel.isClearingSearchCache {
                ProgressView().tint(AppTheme.brand).frame(maxWidth: .infinity)
            }
            if let error = viewModel.searchCacheErrorMessage {
                Text(error).font(.caption).foregroundStyle(AppTheme.statusRed)
            }
        } footer: {
            Text("Force des résultats frais (Google Books/Hardcover/Open Library) sans attendre l'expiration du cache (5 min).")
        }
        .listRowBackground(AppTheme.cardFill)
    }

    @ViewBuilder
    private func emailSection(_ viewModel: ConnectorsViewModel) -> some View {
        @Bindable var viewModel = viewModel

        Section {
            Toggle("Notifications email activées", isOn: $viewModel.emailEnabled)
                .tint(AppTheme.brand)
            Toggle("Nouvelle demande", isOn: $viewModel.emailNotifyNewRequest)
                .tint(AppTheme.brand)
            Toggle("Demande complétée", isOn: $viewModel.emailNotifyComplete)
                .tint(AppTheme.brand)
            Toggle("Demande annulée", isOn: $viewModel.emailNotifyCancel)
                .tint(AppTheme.brand)
            Toggle("Nouveau commentaire", isOn: $viewModel.emailNotifyComment)
                .tint(AppTheme.brand)
            Toggle("Signalement", isOn: $viewModel.emailNotifyReport)
                .tint(AppTheme.brand)
            Toggle("Nouvel utilisateur", isOn: $viewModel.emailNotifyNewUser)
                .tint(AppTheme.brand)
            Toggle("Échec de téléchargement", isOn: $viewModel.emailNotifyDownloadFailed)
                .tint(AppTheme.brand)

            Button("Enregistrer") {
                Task { await viewModel.saveEmailPrefs() }
            }
            .buttonStyle(.borderedProminent)
            .tint(AppTheme.brand)
            .disabled(viewModel.isSavingEmail)
            if viewModel.isSavingEmail {
                ProgressView().tint(AppTheme.brand).frame(maxWidth: .infinity)
            }
            if let error = viewModel.emailErrorMessage {
                Text(error).font(.caption).foregroundStyle(AppTheme.statusRed)
            }
        } header: {
            Text("Notifications email (admin)")
        } footer: {
            Text("Préférences des emails envoyés aux administrateurs, pas la configuration SMTP.")
        }
        .listRowBackground(AppTheme.cardFill)
    }
}
