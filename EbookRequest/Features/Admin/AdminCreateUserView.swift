import SwiftUI

struct AdminCreateUserView: View {
    @Environment(SessionManager.self) private var session
    @Environment(\.dismiss) private var dismiss
    var onCreated: () -> Void

    @State private var username = ""
    @State private var email = ""
    @State private var password = ""
    @State private var role: User.Role = .user
    @State private var isSaving = false
    @State private var errorMessage: String?

    var body: some View {
        ZStack {
            DashboardBackground()

            Form {
                Section("Compte") {
                    TextField("Nom d'utilisateur", text: $username)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    TextField("Email", text: $email)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .keyboardType(.emailAddress)
                    SecureField("Mot de passe (8+ caractères)", text: $password)
                }
                .listRowBackground(AppTheme.cardFill)

                Section("Rôle") {
                    Picker("Rôle", selection: $role) {
                        Text("Utilisateur").tag(User.Role.user)
                        Text("Administrateur").tag(User.Role.admin)
                    }
                    .pickerStyle(.segmented)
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
        .navigationTitle("Nouvel utilisateur")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Annuler") { dismiss() }
            }
            ToolbarItem(placement: .confirmationAction) {
                if isSaving {
                    ProgressView().tint(AppTheme.brand)
                } else {
                    Button("Créer") { Task { await save() } }
                        .disabled(username.isEmpty || email.isEmpty || password.count < 8)
                }
            }
        }
    }

    private func save() async {
        isSaving = true
        errorMessage = nil
        defer { isSaving = false }
        do {
            let service = AdminUsersService(client: session.apiClient)
            try await service.create(username: username, email: email, password: password, role: role)
            onCreated()
        } catch let error as APIError {
            errorMessage = error.errorDescription
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
