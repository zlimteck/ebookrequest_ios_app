import SwiftUI

struct SendByEmailSheet: View {
    let requestId: String
    @Environment(\.dismiss) private var dismiss
    @Environment(SessionManager.self) private var session
    @State private var viewModel: SendByEmailViewModel

    init(requestId: String, client: APIClient) {
        self.requestId = requestId
        _viewModel = State(initialValue: SendByEmailViewModel(requestId: requestId, client: client))
    }

    private var ownEmailLabel: String {
        guard let email = session.currentUser?.email, !email.isEmpty else { return "Mon adresse" }
        return "Mon adresse (\(email))"
    }

    var body: some View {
        ZStack {
            DashboardBackground()

            Form {
                if viewModel.isSent {
                    Section {
                        Label("Email envoyé.", systemImage: "checkmark.circle.fill")
                            .foregroundStyle(AppTheme.statusGreen)
                    }
                    .listRowBackground(AppTheme.cardFill)
                } else {
                    Section {
                        Picker("Destinataire", selection: $viewModel.target) {
                            Text(ownEmailLabel).tag(SendByEmailViewModel.Target.ownEmail)
                            Text("Autre adresse").tag(SendByEmailViewModel.Target.other)
                        }
                        .pickerStyle(.inline)
                        .labelsHidden()

                        if viewModel.target == .other {
                            TextField("nom@exemple.fr", text: $viewModel.customEmail)
                                .keyboardType(.emailAddress)
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()
                        }
                    }
                    .listRowBackground(AppTheme.cardFill)

                    if let error = viewModel.errorMessage {
                        Section {
                            Text(error).foregroundStyle(AppTheme.statusRed)
                        }
                        .listRowBackground(AppTheme.cardFill)
                    }
                }
            }
            .scrollContentBackground(.hidden)
        }
        .navigationTitle("Envoyer par email")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button(viewModel.isSent ? "Fermer" : "Annuler") { dismiss() }
            }
            if !viewModel.isSent {
                ToolbarItem(placement: .confirmationAction) {
                    if viewModel.isSending {
                        ProgressView().tint(AppTheme.brand)
                    } else {
                        Button("Envoyer") { Task { await viewModel.send() } }
                            .disabled(!viewModel.canSend)
                    }
                }
            }
        }
    }
}
