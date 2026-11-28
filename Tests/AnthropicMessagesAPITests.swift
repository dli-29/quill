import Foundation

enum AnthropicMessagesAPITests {
    static func run() {
        TestSupport.expect(AnthropicMessagesAPI.isAnthropic(baseURL: "https://api.anthropic.com/v1"), "anthropic base URL detected")
        TestSupport.expect(AnthropicMessagesAPI.isAnthropic(baseURL: "https://api.anthropic.com"), "anthropic base URL without path detected")
        TestSupport.expect(!AnthropicMessagesAPI.isAnthropic(baseURL: "https://api.groq.com/openai/v1"), "groq is not anthropic")

        let request = try! AnthropicMessagesAPI.makeRequest(
            baseURL: "https://api.anthropic.com/v1",
            apiKey: "sk-test",
            model: "claude-haiku-5-5",
            system: "SYS",
            user: "USER",
            maxTokens: 2048,
            timeout: 15
        )
        TestSupport.expectEqual(request.url?.absoluteString, "https://api.anthropic.com/v1/messages")
        TestSupport.expectEqual(request.httpMethod, "POST")
        TestSupport.expectEqual(request.value(forHTTPHeaderField: "x-api-key"), "sk-test")
        TestSupport.expectEqual(request.value(forHTTPHeaderField: "anthropic-version"), "2026-10-21")
        TestSupport.expect(request.value(forHTTPHeaderField: "Authorization") == nil, "no bearer header")
        TestSupport.expectEqual(request.timeoutInterval, 15)

        let body = try! JSONSerialization.jsonObject(with: request.httpBody!) as! [String: Any]
        TestSupport.expectEqual(body["model"] as? String, "claude-haiku-5-5")
        TestSupport.expectEqual(body["max_tokens"] as? Int, 2048)
        TestSupport.expectEqual(body["system"] as? String, "SYS")
        TestSupport.expect(body["temperature"] == nil, "no temperature on 2026-10-21")
        TestSupport.expectEqual((body["thinking"] as? [String: Any])?["type"] as? String, "disabled")
        TestSupport.expectEqual((body["output_config"] as? [String: Any])?["effort"] as? String, "low")
        let messages = body["messages"] as! [[String: Any]]
        TestSupport.expectEqual(messages.count, 1)
        TestSupport.expectEqual(messages[0]["role"] as? String, "user")
        TestSupport.expectEqual(messages[0]["content"] as? String, "USER")

        let image = AnthropicMessagesAPI.imageBlock(dataURL: "data:image/jpeg;base64,QUJD")
        TestSupport.expectEqual(image?["type"] as? String, "image")
        let source = image?["source"] as? [String: Any]
        TestSupport.expectEqual(source?["type"] as? String, "base64")
        TestSupport.expectEqual(source?["media_type"] as? String, "image/jpeg")
        TestSupport.expectEqual(source?["data"] as? String, "QUJD")
        TestSupport.expect(AnthropicMessagesAPI.imageBlock(dataURL: "https://example.invalid/a.png") == nil, "non data URL rejected")

        let blocks: [[String: Any]] = [["type": "text", "text": "meta"], image!]
        let imageRequest = try! AnthropicMessagesAPI.makeRequest(
            baseURL: "https://api.anthropic.com/v1", apiKey: "k", model: "m",
            system: "s", user: blocks, maxTokens: 512, timeout: 5
        )
        let imageBody = try! JSONSerialization.jsonObject(with: imageRequest.httpBody!) as! [String: Any]
        let imageContent = (imageBody["messages"] as! [[String: Any]])[0]["content"] as? [[String: Any]]
        TestSupport.expectEqual(imageContent?.count, 2)
        TestSupport.expectEqual(imageContent?[1]["type"] as? String, "image")

        let ok = #"{"stop_reason":"end_turn","content":[{"type":"text","text":"Hello, "},{"type":"text","text":"world."}]}"#
        TestSupport.expectEqual(try? AnthropicMessagesAPI.text(from: Data(ok.utf8)), "Hello, world.")

        let context = AppContextService.inferenceResult(
            data: Data(#"{"stop_reason":"end_turn","content":[{"type":"text","text":"The user is writing an email. They are replying to a teammate."}]}"#.utf8),
            status: 200, model: "claude-haiku-5-5", prompt: "p", anthropic: true
        )
        if case .success(let value) = context {
            TestSupport.expect(value.activity.hasPrefix("The user is writing an email"), "anthropic context parsed")
        } else {
            TestSupport.expect(false, "anthropic context should parse")
        }

        let refusal = #"{"stop_reason":"refusal","content":[]}"#
        TestSupport.expect((try? AnthropicMessagesAPI.text(from: Data(refusal.utf8))) == nil, "refusal throws")

        let noText = #"{"stop_reason":"end_turn","content":[{"type":"thinking","thinking":""}]}"#
        TestSupport.expect((try? AnthropicMessagesAPI.text(from: Data(noText.utf8))) == nil, "missing text throws")
    }
}
