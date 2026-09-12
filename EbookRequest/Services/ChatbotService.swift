import Foundation

struct ChatbotService {
    let client: APIClient

    private struct MessagePayload: Encodable { let role: String; let content: String }
    private struct SendPayload: Encodable { let messages: [MessagePayload] }
    private struct SendResponse: Decodable { let reply: String; let remaining: Int? }

    func status() async throws -> ChatbotStatus {
        try await client.send(APIEndpoint(path: "/api/chatbot/status"))
    }

    /// Sends the whole visible history (server keeps only the last 10 messages / 500 chars
    /// each anyway) and gets back the assistant's final reply — tool calls (search, submit
    /// request, etc.) are all resolved server-side, this never sees an intermediate step.
    func send(_ messages: [ChatMessage]) async throws -> (reply: String, remaining: Int?) {
        let payload = SendPayload(messages: messages.map { MessagePayload(role: $0.role.rawValue, content: $0.content) })
        let endpoint = try APIEndpoint.json("/api/chatbot/message", method: .post, body: payload, encoder: await client.jsonEncoder)
        let response: SendResponse = try await client.send(endpoint)
        return (response.reply, response.remaining)
    }
}
