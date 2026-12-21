import Foundation

/// The sound of one bite, worked out here rather than recorded: something
/// crisp giving way between teeth, in a crowd of tiny cracks that thins out,
/// a smaller one as the teeth meet, and a soft thud under both. Each take
/// cracks a little differently, as no two bites sound alike, and sounds the
/// same every time.
struct Crunch {
    /// From -1 to 1, `rate` of them a second.
    let samples: [Double]
    let rate = 44100.0

    init(take: Int) {
        let noise = BiteNoise(seed: UInt64(take))
        let rate = self.rate
        var samples = [Double](repeating: 0, count: Int(0.16 * rate))

        // Each ring of `pitch` starts at `start` and dies away.
        func ring(from start: Double, pitch: Double, dying: Double, loudness: Double) {
            let first = Int(start * rate)
            for sample in first..<min(samples.count, first + Int(7 * dying * rate)) {
                let time = Double(sample - first) / rate
                samples[sample] += loudness * exp(-time / dying) * sin(2 * .pi * pitch * time)
            }
        }

        ring(from: 0, pitch: 140, dying: 0.02, loudness: 0.7)
        for crack in 0..<170 {
            let value = { noise.value(crack * 6 + $0) }
            // Two bursts, each thickest a moment after it starts: the snap,
            // then the teeth meeting.
            let isSnap = value(0) < 0.62
            let late = (value(1) + value(2) * value(2)) * (isSnap ? 0.03 : 0.035)
            let loudness = (0.15 + 0.85 * pow(value(4), 4)) * (isSnap ? 1 : 0.6)
            ring(
                from: (isSnap ? 0 : 0.062) + late,
                // Around 2 kHz, where crunchy sits; crisp is higher, a crackle.
                pitch: 900 * pow(5, value(3)),
                dying: 0.0006 + 0.0018 * value(5),
                loudness: crack.isMultiple(of: 2) ? loudness : -loudness,
            )
        }

        // At a quarter of full scale, as loud as macOS's quieter alert sounds, and silent by its end.
        let loudest = samples.map(abs).max() ?? 1
        self.samples = samples.enumerated().map { sample, value in
            0.25 * value / loudest * min(1, Double(samples.count - 1 - sample) / (0.02 * rate))
        }
    }

    /// The sound as a WAVE file: one channel of 16-bit samples.
    var wave: Data {
        var data = Data()
        func append(_ text: String) { data.append(contentsOf: text.utf8) }
        func append(_ number: some FixedWidthInteger) {
            for byte in 0..<(number.bitWidth / 8) {
                data.append(UInt8(truncatingIfNeeded: number >> (8 * byte)))
            }
        }

        let bytes = UInt32(self.samples.count * 2)
        append("RIFF")
        append(36 + bytes)
        append("WAVEfmt ")
        append(UInt32(16))
        append(UInt16(1))
        append(UInt16(1))
        append(UInt32(self.rate))
        append(UInt32(self.rate) * 2)
        append(UInt16(2))
        append(UInt16(16))
        append("data")
        append(bytes)
        for sample in self.samples {
            append(Int16(sample * Double(Int16.max)))
        }
        return data
    }
}
