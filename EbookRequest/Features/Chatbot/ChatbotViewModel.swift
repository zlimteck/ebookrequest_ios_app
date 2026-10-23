import Foundation
import Observation

/// Which brain answers. `automatic` prefers Apple's larger cloud model, then the on-device one,
/// then the server's configured AI provider.
enum ChatbotEngine: String, CaseIterable, Identifiable, Sendable {
    case automatic, privateCloud, onDevice, server

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .automatic: return "Automatique"
        case .privateCloud: return AppleChatModelKind.privateCloud.displayName
        case .onDevice: return AppleChatModelKind.onDevice.displayName
        case .server: return "Serveur"
        }
    }
}

@MainActor
@Observable
final class ChatbotViewModel {
    var messages: [ChatMessage] = []
    var draft = ""
    var isAvailable = false
    var unavailableReason: String?
    var remaining: Int?
    var limit: Int?
    var isLoadingStatus = false
    var isSending = false
    var errorMessage: String?

    var engine: ChatbotEngine {
        didSet {
            UserDefaults.standard.set(engine.rawValue, forKey: Self.engineKey)
            appleEngine = nil
        }
    }
    private(set) var serverAvailable = false
    /// An admin can switch the assistant off per account; that has to hold for Apple's models too,
    /// which never touch the server's own gate (`POST /api/chatbot/message`).
    private var accountAllowsChatbot = false
    private(set) var availableAppleModels: [AppleChatModelKind] = []

    private let service: ChatbotService
    private let client: APIClient
    private var appleEngine: (kind: AppleChatModelKind, engine: AppleChatEngine)?
    private static let engineKey = "chatbotEngine"

    init(client: APIClient) {
        self.client = client
        self.service = ChatbotService(client: client)
        self.engine = ChatbotEngine(rawValue: UserDefaults.standard.string(forKey: Self.engineKey) ?? "") ?? .automatic
    }

    /// Engines the picker can offer right now.
    var selectableEngines: [ChatbotEngine] {
        var engines: [ChatbotEngine] = [.automatic]
        if availableAppleModels.contains(.privateCloud) { engines.append(.privateCloud) }
        if availableAppleModels.contains(.onDevice) { engines.append(.onDevice) }
        if serverAvailable { engines.append(.server) }
        return engines
    }

    /// The concrete engine `send()` will use, after resolving `automatic` and falling back if
    /// the saved choice stopped being available (e.g. Apple Intelligence turned off).
    private var resolvedEngine: ChatbotEngine? {
        switch engine {
        case .privateCloud where availableAppleModels.contains(.privateCloud): return .privateCloud
        case .onDevice where availableAppleModels.contains(.onDevice): return .onDevice
        case .server where serverAvailable: return .server
        default:
            if availableAppleModels.contains(.privateCloud) { return .privateCloud }
            if availableAppleModels.contains(.onDevice) { return .onDevice }
            return serverAvailable ? .server : nil
        }
    }

    /// The server's daily message quota only applies when the server answers.
    var isUsingServer: Bool { resolvedEngine == .server }

    func loadStatus() async {
        isLoadingStatus = true
        errorMessage = nil
        defer { isLoadingStatus = false }
        availableAppleModels = []
        accountAllowsChatbot = false
        do {
            let status = try await service.status()
            serverAvailable = status.available
            unavailableReason = status.reason
            remaining = status.remaining
            limit = status.limit
            // "no_ai" (no server AI provider) doesn't matter to Apple's models; "disabled" does.
            accountAllowsChatbot = status.reason != "disabled"
        } catch let error as APIError {
            errorMessage = error.errorDescription
        } catch {
            errorMessage = error.localizedDescription
        }
        // Apple's tools call the server anyway, so an unreachable status check fails closed.
        if accountAllowsChatbot {
            availableAppleModels = AppleChatModelKind.allCases.filter(\.isAvailable)
        }
        isAvailable = resolvedEngine != nil
    }

    func send() async {
        let text = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, !isSending else { return }
        messages.append(ChatMessage(role: .user, content: text))
        draft = ""
        isSending = true
        errorMessage = nil
        defer { isSending = false }
        do {
            switch resolvedEngine {
            case .privateCloud:
                try await streamAppleReply(kind: .privateCloud, to: text)
            case .onDevice:
                try await streamAppleReply(kind: .onDevice, to: text)
            default:
                let (reply, newRemaining) = try await service.send(messages)
                messages.append(ChatMessage(role: .assistant, content: reply))
                if let newRemaining {
                    remaining = newRemaining
                }
            }
        } catch let error as APIError {
            errorMessage = error.errorDescription
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    /// Apple sessions keep their own transcript, so only the new message is sent; the reply
    /// grows in place as it streams.
    private func streamAppleReply(kind: AppleChatModelKind, to text: String) async throws {
        if appleEngine?.kind != kind {
            appleEngine = (kind, AppleChatEngine(kind: kind, client: client))
        }
        guard let engine = appleEngine?.engine else { return }
        var replyIndex: Int?
        var lastUIUpdate = Date.distantPast
        let final = try await engine.respond(to: text) { partial in
            // Chunks can arrive faster than the screen refreshes; coalesce to ~20 updates/s.
            guard replyIndex == nil || Date().timeIntervalSince(lastUIUpdate) > 0.05 else { return }
            lastUIUpdate = Date()
            if let index = replyIndex {
                self.messages[index].content = partial
            } else {
                self.messages.append(ChatMessage(role: .assistant, content: partial))
                replyIndex = self.messages.count - 1
            }
        }
        // The last chunk may have been skipped by the throttle above.
        if let index = replyIndex {
            messages[index].content = final
        } else if !final.isEmpty {
            messages.append(ChatMessage(role: .assistant, content: final))
        }
        // Apple's engines never call `POST /api/chatbot/message`, which is where the "succès"
        // counter normally gets incremented server-side — without this, a message answered
        // on-device/via Private Cloud Compute would silently never count. Fire-and-forget: a
        // failure here (offline, older server) shouldn't block or error out the chat itself.
        Task { try? await UserService(client: client).reportChatbotMessageSent() }
    }
}
