import Foundation
import Security

/// Resolves the Team ID / AppIdentifierPrefix actually signed into the running binary, instead
/// of hardcoding one — needed because this app's ipa is distributed unsigned (see
/// `build-unsigned-ipa.yml`) and resigned client-side by whichever AltStore/SideStore/Feather
/// identity each installer uses, which has no reason to share this project's own
/// `N5X9SZ4Q5B` team.
enum KeychainTeamID {
    static let current: String? = resolve()

    private static func resolve() -> String? {
        let probeQuery: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrAccount as String: "com.ebookrequest.ios.teamid-probe",
            kSecReturnAttributes as String: true,
        ]
        SecItemDelete(probeQuery as CFDictionary)
        var result: AnyObject?
        guard SecItemAdd(probeQuery as CFDictionary, &result) == errSecSuccess,
              let attributes = result as? [String: Any],
              let accessGroup = attributes[kSecAttrAccessGroup as String] as? String else {
            return nil
        }
        SecItemDelete(probeQuery as CFDictionary)
        return accessGroup.components(separatedBy: ".").first
    }
}
