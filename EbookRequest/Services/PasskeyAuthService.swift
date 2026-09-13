import AuthenticationServices
import UIKit

/// Thin bridge from `AuthenticationServices`' delegate-based API to async/await. Only ever
/// meaningfully functional in the "Full" build (needs the Associated Domains entitlement to
/// actually create/use a platform passkey) — see `project.yml`'s `EbookRequestFull` target.
@MainActor
final class PasskeyAuthService: NSObject {
    private let relyingPartyIdentifier: String
    private var continuation: CheckedContinuation<ASAuthorization, Error>?

    /// `relyingPartyIdentifier` must be one of `PasskeyAllowedDomains.all` — it also must be
    /// declared in the app's Associated Domains entitlement, or every request here fails at the
    /// OS level regardless of what the server says.
    init(relyingPartyIdentifier: String) {
        self.relyingPartyIdentifier = relyingPartyIdentifier
    }

    func register(challenge: Data, userID: Data, username: String) async throws -> ASAuthorizationPlatformPublicKeyCredentialRegistration {
        let provider = ASAuthorizationPlatformPublicKeyCredentialProvider(relyingPartyIdentifier: relyingPartyIdentifier)
        let request = provider.createCredentialRegistrationRequest(challenge: challenge, name: username, userID: userID)
        let authorization = try await performRequest(request)
        guard let credential = authorization.credential as? ASAuthorizationPlatformPublicKeyCredentialRegistration else {
            throw PasskeyAuthError.unexpectedCredentialType
        }
        return credential
    }

    func authenticate(challenge: Data) async throws -> ASAuthorizationPlatformPublicKeyCredentialAssertion {
        let provider = ASAuthorizationPlatformPublicKeyCredentialProvider(relyingPartyIdentifier: relyingPartyIdentifier)
        let request = provider.createCredentialAssertionRequest(challenge: challenge)
        let authorization = try await performRequest(request)
        guard let credential = authorization.credential as? ASAuthorizationPlatformPublicKeyCredentialAssertion else {
            throw PasskeyAuthError.unexpectedCredentialType
        }
        return credential
    }

    private func performRequest(_ request: ASAuthorizationRequest) async throws -> ASAuthorization {
        try await withCheckedThrowingContinuation { continuation in
            self.continuation = continuation
            let controller = ASAuthorizationController(authorizationRequests: [request])
            controller.delegate = self
            controller.presentationContextProvider = self
            controller.performRequests()
        }
    }
}

enum PasskeyAuthError: LocalizedError {
    case unexpectedCredentialType

    var errorDescription: String? {
        switch self {
        case .unexpectedCredentialType:
            return "Réponse inattendue du système d'authentification."
        }
    }
}

extension PasskeyAuthService: ASAuthorizationControllerDelegate {
    func authorizationController(controller: ASAuthorizationController, didCompleteWithAuthorization authorization: ASAuthorization) {
        continuation?.resume(returning: authorization)
        continuation = nil
    }

    func authorizationController(controller: ASAuthorizationController, didCompleteWithError error: Error) {
        continuation?.resume(throwing: error)
        continuation = nil
    }
}

extension PasskeyAuthService: ASAuthorizationControllerPresentationContextProviding {
    func presentationAnchor(for controller: ASAuthorizationController) -> ASPresentationAnchor {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        if let keyWindow = scenes.flatMap(\.windows).first(where: \.isKeyWindow) {
            return keyWindow
        }
        guard let scene = scenes.first else {
            fatalError("No active window scene to present the passkey sheet on.")
        }
        return UIWindow(windowScene: scene)
    }
}
