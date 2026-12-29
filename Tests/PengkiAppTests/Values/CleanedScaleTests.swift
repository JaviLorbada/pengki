import Testing
@testable import PengkiApp

@Suite("The Cleaned chart's amounts")
struct CleanedScaleTests {
    @Test(arguments: [
        (0, ["2 MB", "1 MB"]),
        (7_100_000, ["8 MB", "4 MB"]),
        (801_000_000, ["1 GB", "500 MB"]),
        (2_000_000_000, ["2 GB", "1 GB"]),
        (8_800_000_000, ["10 GB", "5 GB"]),
        (18_000_000_000, ["20 GB", "10 GB"]),
        (20_000_000_001, ["30 GB", "15 GB"]),
        (101_000_000_000, ["120 GB", "60 GB"]),
        (1_500_000_000_000, ["2 TB", "1 TB"]),
    ] as [(Int64, [String])])
    func `the top line is the first round step over the tallest bar, and the other half of it`(
        bytes: Int64,
        amounts: [String],
    ) {
        let scale = CleanedScale(holding: bytes)
        #expect(scale.top >= bytes)
        #expect(scale.amounts == amounts)
    }
}
