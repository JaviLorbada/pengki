import AVFAudio
import Foundation
import Testing
@testable import PengkiApp

@Suite("Crunch")
struct CrunchTests {
    private let takes = (0..<5).map { Crunch(take: $0) }

    @Test
    func `is over before the next bite can crunch, and leaves no click`() throws {
        for crunch in self.takes {
            #expect(Double(crunch.samples.count) / crunch.rate < 0.18)
            #expect(try abs(#require(crunch.samples.last)) < 0.001)
        }
    }

    @Test
    func `starts with the bite, and never gets loud`() throws {
        for crunch in self.takes {
            let start = crunch.samples.prefix(Int(0.005 * crunch.rate))
            #expect(try #require(start.map(abs).max()) > 0.05)
            #expect(try #require(crunch.samples.map(abs).max()) <= 0.25)
        }
    }

    @Test
    func `each take differs from the others, and is the same every time`() {
        #expect(Set(self.takes.map(\.samples)).count == self.takes.count)
        #expect(Crunch(take: 3).samples == self.takes[3].samples)
    }

    @Test
    func `makes a sound file macOS reads`() throws {
        let home = TemporaryHome()
        let url = URL(fileURLWithPath: "\(home.root)/crunch.wav")
        try self.takes[0].wave.write(to: url)
        let file = try AVAudioFile(forReading: url)
        #expect(file.length == AVAudioFramePosition(self.takes[0].samples.count))
        #expect(file.fileFormat.sampleRate == self.takes[0].rate)
        #expect(file.fileFormat.channelCount == 1)
    }
}
