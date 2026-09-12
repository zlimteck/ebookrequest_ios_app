import Foundation

struct TwoFactorSetup: Decodable {
    let secret: String
    let qrDataUrl: String
    let alreadyEnabled: Bool

    /// The server returns the QR code as a `data:image/png;base64,...` URI.
    var qrImageData: Data? {
        guard let commaIndex = qrDataUrl.firstIndex(of: ",") else { return nil }
        return Data(base64Encoded: String(qrDataUrl[qrDataUrl.index(after: commaIndex)...]))
    }
}

struct TwoFactorVerifySetupResponse: Decodable {
    let success: Bool
    let recoveryCodes: [String]
}
