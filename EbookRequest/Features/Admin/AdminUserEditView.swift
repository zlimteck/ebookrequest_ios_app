import SwiftUI

struct AdminUserEditView: View {
    let user: AdminUser
    let client: APIClient
    var onSave: (AdminUser) -> Void

    @State private var role: User.Role
    @State private var requestLimitText: String
    @State private var requestLimitDaysText: String
    @State private var valentineDirectLimitText: String
    @State private var valentineDirectLimitDaysText: String
    @State private var emailSendLimitText: String
    @State private var emailSendLimitDaysText: String
    @State private var isSaving = false
    @State private var errorMessage: String?
    @State private var stats: AdminUserStats?

    private let service: AdminUsersService

    init(user: AdminUser, client: APIClient, onSave: @escaping (AdminUser) -> Void) {
        self.user = user
        self.client = client
        self.onSave = onSave
        self.service = AdminUsersService(client: client)
        _role = State(initialValue: user.role)
        _requestLimitText = State(initialValue: user.requestLimit.map(String.init) ?? "10")
        _requestLimitDaysText = State(initialValue: user.requestLimitDays.map(String.init) ?? "30")
        _valentineDirectLimitText = State(initialValue: user.valentineDirectLimit.map(String.init) ?? "5")
        _valentineDirectLimitDaysText = State(initialValue: user.valentineDirectLimitDays.map(String.init) ?? "7")
        _emailSendLimitText = State(initialValue: user.emailSendLimit.map(String.init) ?? "10")
        _emailSendLimitDaysText = State(initialValue: user.emailSendLimitDays.map(String.init) ?? "7")
    }

    var body: some View {
        ZStack {
            DashboardBackground()

            Form {
                Section("Compte") {
                    LabeledContent("Nom d'utilisateur", value: user.username)
                        .foregroundStyle(AppTheme.textPrimary)
                    if let email = user.email, !email.isEmpty {
                        LabeledContent("Email", value: email)
                            .foregroundStyle(AppTheme.textPrimary)
                    }
                    if let createdAt = user.createdAt {
                        LabeledContent("Inscription", value: createdAt.formatted(date: .abbreviated, time: .shortened))
                            .foregroundStyle(AppTheme.textPrimary)
                    }
                    if let lastLogin = user.lastLogin {
                        LabeledContent("Dernière connexion", value: lastLogin.formatted(date: .abbreviated, time: .shortened))
                            .foregroundStyle(AppTheme.textPrimary)
                    }
                    if let lastActivity = user.lastActivity {
                        LabeledContent("Dernière activité", value: lastActivity.formatted(date: .abbreviated, time: .shortened))
                            .foregroundStyle(AppTheme.textPrimary)
                    }
                }
                .listRowBackground(AppTheme.cardFill)

                if let stats {
                    Section("Demandes") {
                        LabeledContent("Total", value: String(stats.total))
                            .foregroundStyle(AppTheme.textPrimary)
                        LabeledContent("Complétées", value: String(stats.completed))
                            .foregroundStyle(AppTheme.textPrimary)
                        LabeledContent("En attente", value: String(stats.pending))
                            .foregroundStyle(AppTheme.textPrimary)
                    }
                    .listRowBackground(AppTheme.cardFill)
                }

                Section("Rôle") {
                    Picker("Rôle", selection: $role) {
                        Text("Utilisateur").tag(User.Role.user)
                        Text("Administrateur").tag(User.Role.admin)
                    }
                    .pickerStyle(.segmented)
                }
                .listRowBackground(AppTheme.cardFill)

                Section("Quota de demandes") {
                    LabeledContent("Limite") {
                        TextField("10", text: $requestLimitText)
                            .keyboardType(.numberPad)
                            .multilineTextAlignment(.trailing)
                    }
                    .foregroundStyle(AppTheme.textPrimary)
                    Text("-1 = illimité").font(.caption).foregroundStyle(AppTheme.textTertiary)
                    LabeledContent("Fenêtre (jours)") {
                        TextField("30", text: $requestLimitDaysText)
                            .keyboardType(.numberPad)
                            .multilineTextAlignment(.trailing)
                    }
                    .foregroundStyle(AppTheme.textPrimary)
                }
                .listRowBackground(AppTheme.cardFill)

                Section {
                    LabeledContent("Limite") {
                        TextField("5", text: $valentineDirectLimitText)
                            .keyboardType(.numberPad)
                            .multilineTextAlignment(.trailing)
                    }
                    .foregroundStyle(AppTheme.textPrimary)
                    Text("-1 = illimité").font(.caption).foregroundStyle(AppTheme.textTertiary)
                    LabeledContent("Fenêtre (jours)") {
                        TextField("7", text: $valentineDirectLimitDaysText)
                            .keyboardType(.numberPad)
                            .multilineTextAlignment(.trailing)
                    }
                    .foregroundStyle(AppTheme.textPrimary)
                } header: {
                    Text("Quota Valentine")
                } footer: {
                    Text("S'applique uniquement quand cet utilisateur passe par le compte Valentine admin partagé (pas d'effet s'il a son propre compte).")
                }
                .listRowBackground(AppTheme.cardFill)

                Section {
                    LabeledContent("Limite") {
                        TextField("10", text: $emailSendLimitText)
                            .keyboardType(.numberPad)
                            .multilineTextAlignment(.trailing)
                    }
                    .foregroundStyle(AppTheme.textPrimary)
                    Text("-1 = illimité").font(.caption).foregroundStyle(AppTheme.textTertiary)
                    LabeledContent("Fenêtre (jours)") {
                        TextField("7", text: $emailSendLimitDaysText)
                            .keyboardType(.numberPad)
                            .multilineTextAlignment(.trailing)
                    }
                    .foregroundStyle(AppTheme.textPrimary)
                } header: {
                    Text("Quota d'envois par email")
                } footer: {
                    Text("Limite le nombre de livres qu'il peut envoyer par email (vers une adresse quelconque), pour protéger le serveur mail partagé de l'instance. Ne s'applique jamais aux admins.")
                }
                .listRowBackground(AppTheme.cardFill)

                if let errorMessage {
                    Section {
                        Text(errorMessage).foregroundStyle(AppTheme.statusRed)
                    }
                    .listRowBackground(AppTheme.cardFill)
                }
            }
            .scrollContentBackground(.hidden)
        }
        .navigationTitle(user.username)
        .navigationBarTitleDisplayMode(.inline)
        .task {
            stats = try? await service.stats(id: user.id)
        }
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                if isSaving {
                    ProgressView().tint(AppTheme.brand)
                } else {
                    Button("Enregistrer") { Task { await save() } }
                }
            }
        }
    }

    private func save() async {
        isSaving = true
        errorMessage = nil
        defer { isSaving = false }
        do {
            let updated = try await service.update(
                id: user.id,
                role: role,
                requestLimit: Int(requestLimitText),
                requestLimitDays: Int(requestLimitDaysText),
                valentineDirectLimit: Int(valentineDirectLimitText),
                valentineDirectLimitDays: Int(valentineDirectLimitDaysText),
                emailSendLimit: Int(emailSendLimitText),
                emailSendLimitDays: Int(emailSendLimitDaysText)
            )
            onSave(updated)
        } catch let error as APIError {
            errorMessage = error.errorDescription
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
