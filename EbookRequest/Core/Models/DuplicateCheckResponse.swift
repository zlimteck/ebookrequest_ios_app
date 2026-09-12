import Foundation

struct DuplicateCheckResponse: Decodable, Sendable {
    let success: Bool
    let duplicate: Bool
    let status: RequestStatus?
}

struct AvailabilityCheckResponse: Decodable, Sendable {
    let success: Bool?
    let available: Bool
    let confidence: String?
    let message: String?
    let sources: [String]?
}
