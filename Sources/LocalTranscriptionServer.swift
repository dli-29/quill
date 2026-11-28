import Foundation

final class LocalTranscriptionServer {
    static let shared = LocalTranscriptionServer()
    static let port = 50060
    static let baseURL = "http://127.0.0.1:\(port)/v1"
    static let model = "large-v3-v20240930_626MB"
    static let helperName = "quill-transcriber"

    private let lock = NSLock()
    private var process: Process?

    static func isLocal(baseURL: String) -> Bool {
        guard let host = URL(string: baseURL.trimmingCharacters(in: .whitespacesAndNewlines))?.host?.lowercased() else {
            return false
        }
        return ["127.0.0.1", "localhost", "::1"].contains(host)
    }

    static func effectiveTranscriptionURL(override: String, mainBaseURL: String) -> String {
        let trimmed = override.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty { return trimmed }
        return AnthropicMessagesAPI.isAnthropic(baseURL: mainBaseURL) ? baseURL : mainBaseURL
    }

    static func arguments(modelDirectory: URL) -> [String] {
        [
            "serve",
            "--host", "127.0.0.1",
            "--port", String(port),
            "--model", model,
            "--download-model-path", modelDirectory.path,
            "--download-tokenizer-path", modelDirectory.path
        ]
    }

    static var helperURL: URL? {
        Bundle.main.url(forAuxiliaryExecutable: helperName)
    }

    static var modelDirectory: URL {
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return support.appendingPathComponent("Quill/Models", isDirectory: true)
    }

    var isAvailable: Bool { Self.helperURL != nil }

    func start() {
        lock.lock()
        defer { lock.unlock() }
        guard process?.isRunning != true, let helper = Self.helperURL else { return }
        let directory = Self.modelDirectory
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let task = Process()
        task.executableURL = helper
        task.arguments = Self.arguments(modelDirectory: directory)
        task.standardOutput = FileHandle.nullDevice
        task.standardError = FileHandle.nullDevice
        do {
            try task.run()
            process = task
        } catch {
            process = nil
        }
    }

    func isReady() async -> Bool {
        guard let url = URL(string: "http://127.0.0.1:\(Self.port)/") else { return false }
        var request = URLRequest(url: url)
        request.timeoutInterval = 1
        guard let (_, response) = try? await URLSession.shared.data(for: request) else { return false }
        return (response as? HTTPURLResponse) != nil
    }

    func waitUntilReady(timeout: TimeInterval) async -> Bool {
        let deadline = Date().addingTimeInterval(timeout)
        repeat {
            start()
            if await isReady() { return true }
            try? await Task.sleep(nanoseconds: 500_000_000)
        } while Date() < deadline && !Task.isCancelled
        return false
    }

    func stop() {
        lock.lock()
        defer { lock.unlock() }
        process?.terminate()
        process = nil
    }
}
