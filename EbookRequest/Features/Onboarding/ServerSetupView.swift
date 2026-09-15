import SwiftUI

struct ServerSetupView: View {
    @Environment(SessionManager.self) private var session
    @State private var viewModel: ServerSetupViewModel?
    @FocusState private var focusedField: Field?

    private enum Field {
        case serverURL, accessToken
    }

    var body: some View {
        NavigationStack {
            ZStack {
                DashboardBackground()

                ScrollView {
                    VStack(spacing: 24) {
                        header

                        VStack(spacing: 16) {
                            formField(
                                title: "Adresse du serveur",
                                text: bindingURL,
                                placeholder: "app.mondomaine.fr",
                                field: .serverURL,
                                keyboard: .URL
                            )

                            formField(
                                title: "Token d'accès",
                                text: bindingToken,
                                placeholder: "Depuis Paramètres → Token d'accès",
                                field: .accessToken,
                                isSecure: true
                            )
                        }
                        .dashboardCard(cornerRadius: 24)

                        if let error = viewModel?.errorMessage {
                            Label(error, systemImage: "exclamationmark.triangle.fill")
                                .font(.footnote)
                                .foregroundStyle(AppTheme.statusRed)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }

                        Button {
                            Task { await viewModel?.connect() }
                        } label: {
                            if viewModel?.isConnecting == true {
                                ProgressView().tint(.white).frame(maxWidth: .infinity)
                            } else {
                                Text("Se connecter").frame(maxWidth: .infinity)
                            }
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(AppTheme.brand)
                        .controlSize(.large)
                        .disabled(!(viewModel?.canSubmit ?? false))

                        if viewModel?.isPasskeyAvailableForCurrentServer == true {
                            Button {
                                Task { await viewModel?.loginWithPasskey() }
                            } label: {
                                Label("Se connecter avec Face ID", systemImage: "faceid")
                                    .frame(maxWidth: .infinity)
                            }
                            .controlSize(.large)
                            .tint(AppTheme.brand)
                            .disabled(viewModel?.isConnecting == true)
                        }
                    }
                    .padding(24)
                }
            }
            .navigationTitle("Connexion")
            .navigationBarTitleDisplayMode(.inline)
        }
        .task {
            if viewModel == nil {
                viewModel = ServerSetupViewModel(session: session)
            }
        }
    }

    private var header: some View {
        VStack(spacing: 8) {
            Image("LaunchLogo")
                .resizable()
                .aspectRatio(contentMode: .fit)
                .frame(width: 88, height: 88)
            Text("EbookRequest")
                .font(.title2.bold())
                .foregroundStyle(AppTheme.textPrimary)
            Text("Connectez-vous à votre serveur pour commencer.")
                .font(.subheadline)
                .foregroundStyle(AppTheme.textSecondary)
                .multilineTextAlignment(.center)
        }
        .padding(.top, 32)
    }

    private var bindingURL: Binding<String> {
        Binding(
            get: { viewModel?.serverURLText ?? "" },
            set: { viewModel?.serverURLText = $0 }
        )
    }

    private var bindingToken: Binding<String> {
        Binding(
            get: { viewModel?.accessToken ?? "" },
            set: { viewModel?.accessToken = $0 }
        )
    }

    @ViewBuilder
    private func formField(
        title: String,
        text: Binding<String>,
        placeholder: String,
        field: Field,
        isSecure: Bool = false,
        keyboard: UIKeyboardType = .default
    ) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.caption)
                .foregroundStyle(AppTheme.textSecondary)
            Group {
                if isSecure {
                    SecureField(placeholder, text: text)
                } else {
                    TextField(placeholder, text: text)
                }
            }
            .foregroundStyle(AppTheme.textPrimary)
            .textFieldStyle(.plain)
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
            .keyboardType(keyboard)
            .focused($focusedField, equals: field)
        }
    }
}

#Preview {
    ServerSetupView()
        .environment(SessionManager())
}
