import Foundation
import Observation
import AuthenticationServices

@MainActor
@Observable
final class ServerSetupViewModel {
    var serverURLText: String = ""
    var accessToken: String = ""
    var isConnecting = false
    var errorMessage: String?

    private let session: SessionManager

    /// Only the address is remembered, never the token: a server URL isn't a secret, and logging
    /// out (or being signed out) wipes the saved session, which used to mean retyping it every time.
    private static let lastServerURLKey = "lastServerURL"

    init(session: SessionManager) {
        self.session = session
        if let saved = UserDefaults.standard.string(forKey: Self.lastServerURLKey) {
            serverURLText = saved.hasPrefix("https://") ? String(saved.dropFirst("https://".count)) : saved
        }
    }

    private static func remember(_ url: URL) {
        UserDefaults.standard.set(url.absoluteString, forKey: lastServerURLKey)
    }

    var canSubmit: Bool {
        normalizedURL != nil && !accessToken.trimmingCharacters(in: .whitespaces).isEmpty && !isConnecting
    }

    /// Whether the currently-entered server URL is one of the domains this build actually has
    /// an Associated Domains entitlement for — see `PasskeyAllowedDomains`. Drives whether the
    /// "Se connecter avec Face ID" button even shows, since attempting it for an unlisted
    /// domain fails at the OS level (iOS can't verify the webcredentials association).
    var isPasskeyAvailableForCurrentServer: Bool {
        guard let url = normalizedURL else { return false }
        return PasskeyAllowedDomains.relyingPartyIdentifier(for: url) != nil
    }

    private var normalizedURL: URL? {
        var text = serverURLText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return nil }
        if !text.contains("://") {
            text = "https://" + text
        }
        while text.hasSuffix("/") { text.removeLast() }
        guard let url = URL(string: text), url.host != nil else { return nil }
        return url
    }

    func connect() async {
        guard let url = normalizedURL else {
            errorMessage = "Adresse du serveur invalide."
            return
        }
        let token = accessToken.trimmingCharacters(in: .whitespacesAndNewlines)
        errorMessage = nil
        isConnecting = true
        defer { isConnecting = false }

        do {
            try await session.connect(serverURL: url, accessToken: token)
            Self.remember(url)
        } catch let error as APIError {
            errorMessage = error.errorDescription
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    /// Reuses `session.connect` once a usable token comes back, so the rest of the app never
    /// needs to know a login happened via passkey vs. a pasted token.
    func loginWithPasskey() async {
        guard let url = normalizedURL else {
            errorMessage = "Adresse du serveur invalide."
            return
        }
        errorMessage = nil
        isConnecting = true
        defer { isConnecting = false }

        do {
            guard let relyingPartyIdentifier = PasskeyAllowedDomains.relyingPartyIdentifier(for: url) else {
                throw PasskeyLoginError.server("Le login par passkey n'est pas activé pour ce domaine. Utilisez le token d'accès, ou demandez à l'administrateur de l'app d'ajouter ce domaine.")
            }
            let loginService = PasskeyLoginService(baseURL: url)
            let options = try await loginService.authenticateOptions()
            guard let challenge = WebAuthnBase64.decode(options.challenge) else {
                throw PasskeyLoginError.server("Challenge invalide reçu du serveur.")
            }

            let assertion = try await PasskeyAuthService(relyingPartyIdentifier: relyingPartyIdentifier).authenticate(challenge: challenge)
            let payload = WebAuthnAssertionResponse(
                id: WebAuthnBase64.encode(assertion.credentialID),
                rawId: WebAuthnBase64.encode(assertion.credentialID),
                response: .init(
                    clientDataJSON: WebAuthnBase64.encode(assertion.rawClientDataJSON),
                    authenticatorData: WebAuthnBase64.encode(assertion.rawAuthenticatorData),
                    signature: WebAuthnBase64.encode(assertion.signature),
                    userHandle: assertion.userID.map(WebAuthnBase64.encode)
                )
            )
            let result = try await loginService.authenticateVerify(response: payload, challengeId: options.challengeId)
            guard let token = result.token else {
                throw PasskeyLoginError.server("Le serveur n'a pas renvoyé de token exploitable, mettez-le à jour d'abord.")
            }
            try await session.connect(serverURL: url, accessToken: token)
            Self.remember(url)
        } catch let error as ASAuthorizationError where error.code == .canceled {
            // User dismissed the Face ID / passkey sheet — not a real error, stay quiet.
        } catch let error as APIError {
            errorMessage = error.errorDescription
        } catch let error as PasskeyLoginError {
            errorMessage = error.errorDescription
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
