import AVFAudio
import Foundation
import Testing

/// The recordings `SystemCrunch` plays, as they are in the repository.
/// Nothing is played.
@Suite("System crunch")
struct SystemCrunchTests {
    private let takes: [Take]

    init() throws {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        self.takes = try FileManager.default
            .contentsOfDirectory(at: root.appending(path: "Sounds"), includingPropertiesForKeys: nil)
            .filter { $0.pathExtension == "wav" }
            .map(Take.init)
    }

    @Test
    func `has five takes, each different`() {
        #expect(self.takes.count == 5)
        #expect(Set(self.takes.map(\.samples)).count == 5)
    }

    @Test
    func `each take is short, and leaves no click`() throws {
        for take in self.takes {
            #expect(take.seconds < 0.3)
            #expect(try abs(#require(take.samples.first)) < 0.001)
            #expect(try abs(#require(take.samples.last)) < 0.001)
        }
    }

    @Test
    func `each take starts with the bite, and all are about as loud`() throws {
        for take in self.takes {
            let peak = try #require(take.samples.map(abs).max())
            let start = try #require(take.samples.prefix(Int(0.005 * take.rate)).map(abs).max())
            #expect(start > peak / 10)
            #expect((0.4...0.75).contains(peak))
            // The peak is one moment; how loud it sounds is closer to its average.
            let average = (take.samples.reduce(0) { $0 + $1 * $1 } / Float(take.samples.count)).squareRoot()
            #expect((0.02...0.04).contains(average))
        }
    }

    private struct Take {
        let samples: [Float]
        let rate: Double

        var seconds: Double {
            Double(self.samples.count) / self.rate
        }

        init(file url: URL) throws {
            let file = try AVAudioFile(forReading: url)
            let buffer = try #require(AVAudioPCMBuffer(
                pcmFormat: file.processingFormat,
                frameCapacity: AVAudioFrameCount(file.length),
            ))
            try file.read(into: buffer)
            let samples = unsafe buffer.floatChannelData.map { channels in
                unsafe Array(UnsafeBufferPointer(start: channels[0], count: Int(buffer.frameLength)))
            }
            self.samples = try #require(samples)
            self.rate = file.processingFormat.sampleRate
        }
    }
}
