import SwiftUI

struct EditRequestView: View {
    @Environment(SessionManager.self) private var session
    @Environment(\.dismiss) private var dismiss
    @State private var viewModel: EditRequestViewModel?

    let request: BookRequest
    var onSave: (BookRequest) -> Void

    var body: some View {
        ZStack {
            DashboardBackground()

            Group {
                if let viewModel {
                    @Bindable var viewModel = viewModel
                    Form {
                        Section("Livre") {
                            TextField("Titre", text: $viewModel.title)
                            TextField("Auteur", text: $viewModel.author)
                            TextField("Lien source", text: $viewModel.link)
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()
                                .keyboardType(.URL)
                            TextField("Couverture (URL de l'image)", text: $viewModel.thumbnail)
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()
                                .keyboardType(.URL)
                        }
                        .listRowBackground(AppTheme.cardFill)

                        Section("Détails") {
                            TextField("Description", text: $viewModel.description, axis: .vertical)
                                .lineLimit(3...8)
                            TextField("Nombre de pages", text: $viewModel.pageCountText)
                                .keyboardType(.numberPad)
                            VStack(alignment: .leading, spacing: 4) {
                                TextField("Date de publication (AAAA, AAAA-MM ou AAAA-MM-JJ)", text: $viewModel.publishedDate)
                                    .keyboardType(.numbersAndPunctuation)
                                if !viewModel.isPublishedDateValid {
                                    Text("Format attendu : 2024, 2024-06 ou 2024-06-15.")
                                        .font(.caption)
                                        .foregroundStyle(AppTheme.statusRed)
                                }
                            }
                        }
                        .listRowBackground(AppTheme.cardFill)

                        Section("Préférences") {
                            Picker("Format", selection: $viewModel.format) {
                                ForEach(RequestFormat.allCases) { format in
                                    Text(format.displayName).tag(format)
                                }
                            }
                            TextField("Commentaire pour l'admin", text: $viewModel.userComment, axis: .vertical)
                                .lineLimit(3...6)
                        }
                        .listRowBackground(AppTheme.cardFill)

                        if let errorMessage = viewModel.errorMessage {
                            Section {
                                Text(errorMessage).foregroundStyle(AppTheme.statusRed)
                            }
                            .listRowBackground(AppTheme.cardFill)
                        }
                    }
                    .scrollContentBackground(.hidden)
                } else {
                    ProgressView().tint(AppTheme.brand)
                }
            }
        }
        .navigationTitle("Modifier la demande")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Annuler") { dismiss() }
            }
            ToolbarItem(placement: .confirmationAction) {
                if viewModel?.isSaving == true {
                    ProgressView()
                } else {
                    Button("Enregistrer") {
                        Task {
                            if let updated = await viewModel?.save() {
                                onSave(updated)
                                dismiss()
                            }
                        }
                    }
                    .disabled(viewModel?.canSave != true)
                }
            }
        }
        .task {
            if viewModel == nil {
                viewModel = EditRequestViewModel(request: request, client: session.apiClient)
            }
        }
    }
}
