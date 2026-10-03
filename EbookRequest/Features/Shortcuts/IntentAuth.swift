import Foundation

/// Every out-of-process `AppIntent` (`openAppWhenRun: false`) needs its own `APIClient` built
/// from the stored credentials — there's no running `SessionManager` to borrow one from. Small
/// shared helper so each intent/entity query doesn't repeat the same five lines.
enum IntentAuth {
    static func client() async -> APIClient? {
        guard let credentials = CredentialsStore().load() else { return nil }
        let client = APIClient()
        await client.configure(baseURL: credentials.serverURL, accessToken: credentials.accessToken)
        return client
    }
}
