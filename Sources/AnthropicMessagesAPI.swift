import Foundation

enum AnthropicMessagesAPI {
    static let defaultBaseURL = "https://api.anthropic.com/v1"
    static let defaultModel = "claude-haiku-5-5"
    static let apiVersion = "2026-10-21"

    static func isAnthropic(baseURL: String) -> Bool {
        URL(string: baseURL)?.host?.lowercased().hasSuffix("anthropic.com") ?? false
    }

    static func makeRequest(
        baseURL: String,
        apiKey: String,
        model: String,
        system: String,
        user: Any,
        maxTokens: Int,
        timeout: TimeInterval
    ) throws -> URLRequest {
        var root = baseURL.trimmingCharacters(in: .whitespacesAndNewlines)
        while root.hasSuffix("/") { root.removeLast() }
        if !root.hasSuffix("/v1") { root += "/v1" }
        guard let url = URL(string: root + "/messages") else {
            throw PostProcessingError.invalidInput("Invalid Anthropic base URL")
        }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.timeoutInterval = timeout
        request.setValue(apiKey, forHTTPHeaderField: "x-api-key")
        request.setValue(apiVersion, forHTTPHeaderField: "anthropic-version")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        let payload: [String: Any] = [
            "model": model,
            "max_tokens": maxTokens,
            "system": system,
            "thinking": ["type": "disabled"],
            "output_config": ["effort": "low"],
            "messages": [["role": "user", "content": user]]
        ]
        request.httpBody = try JSONSerialization.data(withJSONObject: payload)
        return request
    }

    static func imageBlock(dataURL: String) -> [String: Any]? {
        guard dataURL.hasPrefix("data:"),
              let comma = dataURL.firstIndex(of: ","),
              let semicolon = dataURL[..<comma].firstIndex(of: ";"),
              dataURL[semicolon..<comma] == ";base64" else { return nil }
        let mediaType = String(dataURL[dataURL.index(dataURL.startIndex, offsetBy: 5)..<semicolon])
        let payload = String(dataURL[dataURL.index(after: comma)...])
        guard mediaType.hasPrefix("image/"), !payload.isEmpty else { return nil }
        return ["type": "image", "source": ["type": "base64", "media_type": mediaType, "data": payload]]
    }

    static func text(from data: Data) throws -> String {
        guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw PostProcessingError.invalidResponse("Anthropic response is not a JSON object")
        }
        if json["stop_reason"] as? String == "refusal" {
            throw PostProcessingError.invalidResponse("Anthropic model declined the request")
        }
        let blocks = json["content"] as? [[String: Any]] ?? []
        let text = blocks.compactMap { $0["type"] as? String == "text" ? $0["text"] as? String : nil }.joined()
        guard !text.isEmpty else {
            throw PostProcessingError.invalidResponse("Missing Anthropic text content")
        }
        return text
    }
}
