import AVFoundation
import Foundation

enum AudioSilenceDetectorTests {
    static func run() {
        let rate = 16_000.0
        let second = Int(rate)
        TestSupport.expect(AudioSilenceDetector.isSilent(samples: [Float](repeating: 0, count: second * 2), sampleRate: rate), "digital silence is silent")
        let noise = (0..<second * 2).map { _ in Float.random(in: -0.002...0.002) }
        TestSupport.expect(AudioSilenceDetector.isSilent(samples: noise, sampleRate: rate), "room noise is silent")
        var click = [Float](repeating: 0, count: second)
        for i in 1000..<1160 { click[i] = 0.5 }
        TestSupport.expect(AudioSilenceDetector.isSilent(samples: click, sampleRate: rate), "a 10 ms click is silent")
        TestSupport.expect(!AudioSilenceDetector.isSilent(samples: tone(seconds: 0.5, amplitude: 0.05, rate: rate), sampleRate: rate), "a quiet tone is speech")
        TestSupport.expect(!AudioSilenceDetector.isSilent(fileURL: URL(fileURLWithPath: "/nonexistent.wav")), "unreadable files are sent on")
        testFileRoundTrip(rate: rate)
    }

    private static func tone(seconds: Double, amplitude: Float, rate: Double) -> [Float] {
        (0..<Int(rate * seconds)).map { amplitude * sinf(2 * .pi * 220 * Float($0) / Float(rate)) }
    }

    private static func testFileRoundTrip(rate: Double) {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("quill-silence-tests-\(UUID().uuidString)")
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        let silent = dir.appendingPathComponent("silent.wav")
        let spoken = dir.appendingPathComponent("tone.wav")
        write([Float](repeating: 0, count: Int(rate)), to: silent, rate: rate)
        write(tone(seconds: 1, amplitude: 0.2, rate: rate), to: spoken, rate: rate)
        TestSupport.expect(AudioSilenceDetector.isSilent(fileURL: silent), "silent 16-bit file is silent")
        TestSupport.expect(!AudioSilenceDetector.isSilent(fileURL: spoken), "tone 16-bit file is speech")
    }

    private static func write(_ samples: [Float], to url: URL, rate: Double) {
        let settings: [String: Any] = [
            AVFormatIDKey: kAudioFormatLinearPCM,
            AVSampleRateKey: rate,
            AVNumberOfChannelsKey: 1,
            AVLinearPCMBitDepthKey: 16,
            AVLinearPCMIsFloatKey: false
        ]
        guard let file = try? AVAudioFile(forWriting: url, settings: settings),
              let buffer = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: AVAudioFrameCount(samples.count))
        else { return }
        buffer.frameLength = AVAudioFrameCount(samples.count)
        samples.withUnsafeBufferPointer { buffer.floatChannelData![0].update(from: $0.baseAddress!, count: samples.count) }
        try? file.write(from: buffer)
    }
}
