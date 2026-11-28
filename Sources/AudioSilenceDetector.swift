import AVFoundation

enum AudioSilenceDetector {
    static let windowSeconds = 0.02
    static let speechRMSThreshold: Float = 0.005
    static let minimumLoudWindows = 10

    static func isSilent(fileURL: URL) -> Bool {
        guard let file = try? AVAudioFile(forReading: fileURL),
              file.length > 0,
              let buffer = AVAudioPCMBuffer(
                pcmFormat: file.processingFormat,
                frameCapacity: AVAudioFrameCount(file.length)
              ),
              (try? file.read(into: buffer)) != nil,
              let channel = buffer.floatChannelData?[0]
        else { return false }
        let samples = UnsafeBufferPointer(start: channel, count: Int(buffer.frameLength))
        return isSilent(samples: samples, sampleRate: file.processingFormat.sampleRate)
    }

    static func isSilent<S: RandomAccessCollection>(samples: S, sampleRate: Double) -> Bool where S.Element == Float, S.Index == Int {
        let window = max(1, Int(sampleRate * windowSeconds))
        let threshold = speechRMSThreshold * speechRMSThreshold
        var loudWindows = 0
        var start = samples.startIndex
        while start < samples.endIndex {
            let end = min(start + window, samples.endIndex)
            var sum: Float = 0
            for i in start..<end { sum += samples[i] * samples[i] }
            if sum / Float(end - start) >= threshold {
                loudWindows += 1
                if loudWindows >= minimumLoudWindows { return false }
            }
            start = end
        }
        return true
    }
}
