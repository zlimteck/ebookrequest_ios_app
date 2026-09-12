import Foundation

/// base64url (no padding) — the encoding WebAuthn/`@simplewebauthn` uses for every binary
/// field (challenge, credential IDs, signatures...), distinct from standard base64.
enum WebAuthnBase64 {
    static func decode(_ base64url: String) -> Data? {
        var base64 = base64url
            .replacingOccurrences(of: "-", with: "+")
            .replacingOccurrences(of: "_", with: "/")
        while base64.count % 4 != 0 {
            base64.append("=")
        }
        return Data(base64Encoded: base64)
    }

    static func encode(_ data: Data) -> String {
        data.base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }
}

/// Wire shapes matching `@simplewebauthn/server`'s expected JSON — every binary field is a
/// base64url string, matching the browser's own `PublicKeyCredential.toJSON()` output (what
/// the web frontend already sends, and what the server was built to parse).
struct WebAuthnAttestationResponse: Encodable {
    struct Attestation: Encodable {
        let clientDataJSON: String
        let attestationObject: String
    }

    let id: String
    let rawId: String
    let type = "public-key"
    let response: Attestation
    let clientExtensionResults = WebAuthnEmptyObject()
}

struct WebAuthnAssertionResponse: Encodable {
    struct Assertion: Encodable {
        let clientDataJSON: String
        let authenticatorData: String
        let signature: String
        let userHandle: String?
    }

    let id: String
    let rawId: String
    let type = "public-key"
    let response: Assertion
    let clientExtensionResults = WebAuthnEmptyObject()
}

struct WebAuthnEmptyObject: Encodable {}
