import Foundation

private actor HeaderRecorder {
    private(set) var requests: [URLRequest] = []
    func append(_ request: URLRequest) { requests.append(request) }
}

enum LocalTranscriptionServerTests {
    static func run() async {
        TestSupport.expect(LocalTranscriptionServer.isLocal(baseURL: "http://127.0.0.1:50060/v1"), "loopback IP is local")
        TestSupport.expect(LocalTranscriptionServer.isLocal(baseURL: "http://localhost:50060/v1"), "localhost is local")
        TestSupport.expect(!LocalTranscriptionServer.isLocal(baseURL: "https://api.groq.com/openai/v1"), "groq is not local")
        TestSupport.expect(!LocalTranscriptionServer.isLocal(baseURL: "https://127.0.0.1.example.invalid/v1"), "lookalike host is not local")
        TestSupport.expectEqual(LocalTranscriptionServer.baseURL, "http://127.0.0.1:50060/v1")

        TestSupport.expectEqual(LocalTranscriptionServer.effectiveTranscriptionURL(override: "", mainBaseURL: "https://api.anthropic.com/v1"), LocalTranscriptionServer.baseURL)
        TestSupport.expectEqual(LocalTranscriptionServer.effectiveTranscriptionURL(override: "  ", mainBaseURL: "https://api.groq.com/openai/v1"), "https://api.groq.com/openai/v1")
        TestSupport.expectEqual(LocalTranscriptionServer.effectiveTranscriptionURL(override: " https://api.groq.com/openai/v1 ", mainBaseURL: "https://api.anthropic.com/v1"), "https://api.groq.com/openai/v1")

        let models = URL(fileURLWithPath: "/tmp/quill-models")
        let args = LocalTranscriptionServer.arguments(modelDirectory: models)
        TestSupport.expectEqual(Array(args.prefix(1)), ["serve"])
        func value(_ flag: String) -> String? {
            guard let index = args.firstIndex(of: flag), index + 1 < args.count else { return nil }
            return args[index + 1]
        }
        TestSupport.expectEqual(value("--host"), "127.0.0.1")
        TestSupport.expectEqual(value("--port"), "50060")
        TestSupport.expectEqual(value("--model"), LocalTranscriptionServer.model)
        TestSupport.expectEqual(value("--download-model-path"), "/tmp/quill-models")
        TestSupport.expectEqual(value("--download-tokenizer-path"), "/tmp/quill-models")

        let recorder = HeaderRecorder()
        let stub: @Sendable (URLRequest) async throws -> (Data, URLResponse) = { request in
            await recorder.append(request)
            return (Data(), HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!)
        }

        let localValid = await TranscriptionService.validateAPIKey("", baseURL: LocalTranscriptionServer.baseURL, transport: stub)
        TestSupport.expect(localValid, "local server needs no key")
        let localRequestCount = await recorder.requests.count
        TestSupport.expectEqual(localRequestCount, 0)

        let claudeValid = await TranscriptionService.validateAPIKey("sk-ant-test", baseURL: "https://api.anthropic.com/v1", transport: stub)
        TestSupport.expect(claudeValid, "anthropic key validated")
        let claudeRequest = await recorder.requests.last
        TestSupport.expectEqual(claudeRequest?.url?.absoluteString, "https://api.anthropic.com/v1/models")
        TestSupport.expectEqual(claudeRequest?.value(forHTTPHeaderField: "x-api-key"), "sk-ant-test")
        TestSupport.expectEqual(claudeRequest?.value(forHTTPHeaderField: "anthropic-version"), AnthropicMessagesAPI.apiVersion)
        TestSupport.expect(claudeRequest?.value(forHTTPHeaderField: "Authorization") == nil, "no bearer header for anthropic")

        _ = await TranscriptionService.validateAPIKey("gsk-test", baseURL: "https://api.groq.com/openai/v1", transport: stub)
        let groqRequest = await recorder.requests.last
        TestSupport.expectEqual(groqRequest?.value(forHTTPHeaderField: "Authorization"), "Bearer gsk-test")
    }
}
