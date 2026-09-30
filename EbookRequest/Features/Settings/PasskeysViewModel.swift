import Foundation
import Observation
import AuthenticationServices

@MainActor
@Observable
final class PasskeysViewModel {
    var passkeys: [Passkey] = []
    var isLoading = false
    var isSubmitting = false
    var errorMessage: String?

    private let service: PasskeyService

    init(client: APIClient) {
        self.service = PasskeyService(client: client)
    }

    func createPasskey(name: String) async {
        let trimmedName = name.trimmingCharacters(in: .whitespaces)
        guard !trimmedName.isEmpty else { return }
        isSubmitting = true
        errorMessage = nil
        defer { isSubmitting = false }
        do {
            guard let serverURL = await service.client.configuredServerURL,
                  let relyingPartyIdentifier = PasskeyAllowedDomains.relyingPartyIdentifier(for: serverURL) else {
                throw PasskeyLoginError.server("La création de passkey n'est pas activée pour ce domaine. Demandez à l'administrateur de l'app de l'ajouter.")
            }
            let options = try await service.registerOptions()
            guard let challenge = WebAuthnBase64.decode(options.challenge),
                  let userID = WebAuthnBase64.decode(options.user.id) else {
                throw PasskeyLoginError.server("Options d'enregistrement invalides reçues du serveur.")
            }
            let credential = try await PasskeyAuthService(relyingPartyIdentifier: relyingPartyIdentifier).register(challenge: challenge, userID: userID, username: options.user.name)
            let payload = WebAuthnAttestationResponse(
                id: WebAuthnBase64.encode(credential.credentialID),
                rawId: WebAuthnBase64.encode(credential.credentialID),
                response: .init(
                    clientDataJSON: WebAuthnBase64.encode(credential.rawClientDataJSON),
                    attestationObject: WebAuthnBase64.encode(credential.rawAttestationObject ?? Data())
                )
            )
            try await service.registerVerify(response: payload, name: trimmedName)
            await load()
        } catch let error as ASAuthorizationError where error.code == .canceled {
            // User dismissed the Face ID / passkey sheet — not a real error, stay quiet.
        } catch is ASAuthorizationError {
            // A third-party password manager (Bitwarden, 1Password…) can be the one fulfilling
            // this platform passkey request instead of iCloud Keychain, if the user picked it
            // from the system's provider sheet or set it as their default AutoFill provider —
            // and its own FIDO2 implementation can fail for reasons entirely outside our app or
            // server (confirmed: a known open Bitwarden bug, github.com/bitwarden/ios#2919,
            // failing during its own vault-save step, well after our part of the flow already
            // succeeded). The raw `ASAuthorizationError` here is generic ("the operation
            // couldn't be completed") and gives no hint of that, so a targeted message beats it.
            errorMessage = "La création a échoué dans votre gestionnaire de mots de passe (pas dans EbookRequest). Réessayez, ou choisissez iCloud Trousseau comme fournisseur si un autre gestionnaire (Bitwarden, 1Password…) est actif."
        } catch let error as APIError {
            errorMessage = error.errorDescription
        } catch let error as PasskeyLoginError {
            errorMessage = error.errorDescription
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func load() async {
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }
        do {
            passkeys = try await service.list()
        } catch let error as APIError {
            errorMessage = error.errorDescription
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func rename(_ passkey: Passkey, to name: String) async {
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return }
        isSubmitting = true
        errorMessage = nil
        defer { isSubmitting = false }
        do {
            try await service.rename(credentialID: passkey.credentialID, name: trimmed)
            if let index = passkeys.firstIndex(where: { $0.id == passkey.id }) {
                passkeys[index].name = trimmed
            }
        } catch let error as APIError {
            errorMessage = error.errorDescription
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func delete(_ passkey: Passkey) async {
        do {
            try await service.delete(credentialID: passkey.credentialID)
            passkeys.removeAll { $0.id == passkey.id }
        } catch let error as APIError {
            errorMessage = error.errorDescription
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
