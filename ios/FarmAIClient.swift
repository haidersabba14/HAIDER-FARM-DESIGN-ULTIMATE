import Foundation

enum FarmAIAction: String, Decodable {
    case removeCategory = "remove_category"
    case moveCategory = "move_category"
    case symmetry
    case compact
    case unsupported
}

struct FarmAICommandResponse: Decodable {
    let action: FarmAIAction
    let category: FarmCategory?
    let explanation: String
    let provider: String?
}

private struct FarmAIRequest: Encodable {
    struct InventoryEntry: Encodable {
        let name: String
        let category: String
        let quantity: Int
    }
    struct LayoutEntry: Encodable {
        struct Item: Encodable {
            let name: String
            let category: String
            let x: Int
            let y: Int
        }
        let width: Int
        let height: Int
        let items: [Item]
    }
    let command: String
    let provider: String
    let inventory: [InventoryEntry]
    let layout: LayoutEntry
}

struct FarmAIHealthResponse: Decodable {
    struct Providers: Decodable {
        let gemini: Bool
        let groq: Bool
        let puter: Bool
        let pollinations: Bool
    }
    let ok: Bool
    let providers: Providers
}

enum FarmAIClientError: LocalizedError {
    case invalidResponse
    case server(String)

    var errorDescription: String? {
        switch self {
        case .invalidResponse: return "The AI service returned an unreadable response."
        case .server(let message): return message
        }
    }
}

enum FarmAIClient {
    static let endpoint = URL(string: "https://haider-farm-design-ai.haider-sabba.workers.dev/v1/design/interpret")!

    static func health() async throws -> FarmAIHealthResponse {
        let url = URL(string: "https://haider-farm-design-ai.haider-sabba.workers.dev/health")!
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.timeoutInterval = 15
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            throw FarmAIClientError.server("Could not reach the AI gateway.")
        }
        return try JSONDecoder().decode(FarmAIHealthResponse.self, from: data)
    }

    static func interpret(command: String, provider: String, inventory: [FarmItem], layout: FarmLayout) async throws -> FarmAICommandResponse {
        let requestBody = FarmAIRequest(
            command: command,
            provider: provider,
            inventory: inventory.map { .init(name: $0.name, category: $0.category.rawValue, quantity: $0.quantity) },
            layout: .init(
                width: layout.width,
                height: layout.height,
                items: layout.items.map { .init(name: $0.inventoryName, category: $0.category.rawValue, x: $0.x, y: $0.y) }
            )
        )
        var request = URLRequest(url: endpoint)
        request.httpMethod = "POST"
        request.timeoutInterval = 35
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.httpBody = try JSONEncoder().encode(requestBody)
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw FarmAIClientError.invalidResponse }
        guard (200..<300).contains(http.statusCode) else {
            let payload = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]
            let message = payload?["message"] as? String ?? payload?["error"] as? String ?? "AI request failed (HTTP \(http.statusCode))."
            throw FarmAIClientError.server(message)
        }
        return try JSONDecoder().decode(FarmAICommandResponse.self, from: data)
    }
}
