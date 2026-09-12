import SwiftUI
import UIKit

struct TwoFactorSetupView: View {
    let client: APIClient
    var onEnabled: () -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var service: TwoFactorService?
    @State private var setup: TwoFactorSetup?
    @State private var code = ""
    @State private var recoveryCodes: [String]?
    @State private var isVerifying = false
    @State private var errorMessage: String?

    var body: some View {
        ZStack {
            DashboardBackground()

            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    if let recoveryCodes {
                        recoveryCodesSection(recoveryCodes)
                    } else if let setup {
                        setupSection(setup)
                    } else {
                        ProgressView().tint(AppTheme.brand).frame(maxWidth: .infinity)
                    }
                }
                .padding(20)
            }
        }
        .navigationTitle("Double authentification")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button(recoveryCodes == nil ? "Annuler" : "Fermer") {
                    if recoveryCodes != nil { onEnabled() }
                    dismiss()
                }
            }
        }
        .task {
            if service == nil {
                service = TwoFactorService(client: client)
            }
            await loadSetup()
        }
    }

    private func loadSetup() async {
        guard let service else { return }
        do {
            setup = try await service.setup()
        } catch let error as APIError {
            errorMessage = error.errorDescription
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    @ViewBuilder
    private func setupSection(_ setup: TwoFactorSetup) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("1. Scannez ce QR code avec votre application d'authentification (Google Authenticator, Authy, etc.)")
                .font(.subheadline)
                .foregroundStyle(AppTheme.textSecondary)

            if let data = setup.qrImageData, let uiImage = UIImage(data: data) {
                Image(uiImage: uiImage)
                    .resizable()
                    .interpolation(.none)
                    .aspectRatio(contentMode: .fit)
                    .frame(width: 200, height: 200)
                    .padding(12)
                    .background(Color.white, in: .rect(cornerRadius: 12))
                    .frame(maxWidth: .infinity)
            }

            Text("Ou entrez cette clé manuellement : \(setup.secret)")
                .font(.caption.monospaced())
                .foregroundStyle(AppTheme.textTertiary)
        }
        .dashboardCard()

        VStack(alignment: .leading, spacing: 12) {
            Text("2. Entrez le code à 6 chiffres généré")
                .font(.subheadline)
                .foregroundStyle(AppTheme.textSecondary)

            TextField("123456", text: $code)
                .keyboardType(.numberPad)
                .textFieldStyle(.roundedBorder)

            if let errorMessage {
                Text(errorMessage).font(.caption).foregroundStyle(AppTheme.statusRed)
            }

            Button {
                Task { await verify() }
            } label: {
                if isVerifying {
                    ProgressView().tint(.white).frame(maxWidth: .infinity)
                } else {
                    Text("Activer la double authentification").frame(maxWidth: .infinity)
                }
            }
            .buttonStyle(.borderedProminent)
            .tint(AppTheme.brand)
            .disabled(code.count < 6 || isVerifying)
        }
        .dashboardCard()
    }

    private func verify() async {
        guard let service else { return }
        isVerifying = true
        errorMessage = nil
        defer { isVerifying = false }
        do {
            recoveryCodes = try await service.verifySetup(code: code)
        } catch let error as APIError {
            errorMessage = error.errorDescription
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func recoveryCodesSection(_ codes: [String]) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("Double authentification activée", systemImage: "checkmark.shield.fill")
                .font(.headline)
                .foregroundStyle(AppTheme.statusGreen)

            Text("Conservez ces codes de récupération dans un endroit sûr. Chacun ne peut être utilisé qu'une seule fois si vous perdez l'accès à votre application d'authentification.")
                .font(.subheadline)
                .foregroundStyle(AppTheme.textSecondary)

            VStack(alignment: .leading, spacing: 6) {
                ForEach(codes, id: \.self) { code in
                    Text(code)
                        .font(.system(.body, design: .monospaced))
                        .foregroundStyle(AppTheme.textPrimary)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .dashboardCard(cornerRadius: 14, padding: 14)
        }
        .dashboardCard()
    }
}
