import SwiftUI

/// Lists registered passkeys. In the Full build, new ones can also be created here (Face ID,
/// via `PasskeyAuthService`); the lite build can only manage passkeys registered elsewhere
/// (the web app) — see `PasskeyService`.
struct PasskeysView: View {
    @Environment(SessionManager.self) private var session
    @State private var viewModel: PasskeysViewModel?
    @State private var renamingPasskey: Passkey?
    @State private var renameText = ""
    #if FULL_BUILD
    @State private var isPresentingNewPasskeyPrompt = false
    @State private var newPasskeyName = ""
    #endif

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
        .navigationTitle("Passkeys")
        .navigationBarTitleDisplayMode(.inline)
        #if FULL_BUILD
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    newPasskeyName = ""
                    isPresentingNewPasskeyPrompt = true
                } label: {
                    Image(systemName: "plus")
                }
            }
        }
        .alert("Nouvelle passkey", isPresented: $isPresentingNewPasskeyPrompt) {
            TextField("Nom (ex: iPhone de Zach)", text: $newPasskeyName)
            Button("Annuler", role: .cancel) {}
            Button("Créer") {
                Task { await viewModel?.createPasskey(name: newPasskeyName) }
            }
        }
        #endif
        .alert("Renommer la passkey", isPresented: Binding(
            get: { renamingPasskey != nil },
            set: { if !$0 { renamingPasskey = nil } }
        )) {
            TextField("Nom", text: $renameText)
            Button("Annuler", role: .cancel) { renamingPasskey = nil }
            Button("Renommer") {
                if let passkey = renamingPasskey {
                    Task { await viewModel?.rename(passkey, to: renameText) }
                }
                renamingPasskey = nil
            }
        }
        .task {
            if viewModel == nil {
                viewModel = PasskeysViewModel(client: session.apiClient)
            }
            await viewModel?.load()
        }
    }

    @ViewBuilder
    private func content(_ viewModel: PasskeysViewModel) -> some View {
        List {
            Section {
                #if FULL_BUILD
                Text("Créez une passkey avec Face ID depuis le bouton « + », ou gérez celles créées depuis l'interface web (Réglages → Sécurité).")
                    .font(.caption)
                    .foregroundStyle(AppTheme.textTertiary)
                #else
                Text("Les passkeys se créent depuis l'interface web (Réglages → Sécurité). Cet écran permet de les consulter, les renommer ou les révoquer depuis votre appareil.")
                    .font(.caption)
                    .foregroundStyle(AppTheme.textTertiary)
                #endif
            }
            .listRowSeparator(.hidden)
            .listRowBackground(Color.clear)

            if let errorMessage = viewModel.errorMessage {
                Label(errorMessage, systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(AppTheme.statusRed)
                    .listRowSeparator(.hidden)
                    .listRowBackground(Color.clear)
            }

            if viewModel.passkeys.isEmpty && !viewModel.isLoading {
                ContentUnavailableView(
                    "Aucune passkey",
                    systemImage: "person.badge.key.fill",
                    description: Text("Enregistrez-en une depuis l'interface web pour la voir apparaître ici.")
                )
                .listRowSeparator(.hidden)
                .listRowBackground(Color.clear)
            } else {
                ForEach(viewModel.passkeys) { passkey in
                    passkeyRow(passkey)
                        .dashboardCard(cornerRadius: 16, padding: 12)
                        .listRowSeparator(.hidden)
                        .listRowBackground(Color.clear)
                        .listRowInsets(EdgeInsets(top: 4, leading: 20, bottom: 4, trailing: 20))
                        .swipeActions(edge: .trailing) {
                            Button(role: .destructive) {
                                Task { await viewModel.delete(passkey) }
                            } label: {
                                Label("Supprimer", systemImage: "trash")
                            }
                            Button {
                                renameText = passkey.name
                                renamingPasskey = passkey
                            } label: {
                                Label("Renommer", systemImage: "pencil")
                            }
                            .tint(AppTheme.brand)
                        }
                }
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .refreshable { await viewModel.load() }
    }

    private func passkeyRow(_ passkey: Passkey) -> some View {
        HStack(spacing: 14) {
            Image(systemName: "person.badge.key.fill")
                .font(.title2)
                .foregroundStyle(AppTheme.brand)
                .frame(width: 32)

            VStack(alignment: .leading, spacing: 4) {
                Text(passkey.name)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(AppTheme.textPrimary)
                if let createdAt = passkey.createdAt {
                    Text("Ajoutée le \(createdAt.formatted(date: .abbreviated, time: .omitted))")
                        .font(.caption)
                        .foregroundStyle(AppTheme.textSecondary)
                }
            }

            Spacer()
        }
    }
}
