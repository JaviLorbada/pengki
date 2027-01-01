import CoreGraphics
import PengkiKit
import Testing
@testable import PengkiApp

@Suite("The Cleaned chart's bars")
struct CleanedChartLayoutTests {
    private let record: CleanedRecord

    init() throws {
        self.record = try CleanedRecord()
    }

    private func pieces(_ megabytes: [Item: Int64]) throws -> [CleanedPiece] {
        let lines = try megabytes.map { try self.record.clean(self.record.ago(0), $1, of: $0) }
        return CleanedChartLayout(self.record.summary(lines).bars).pieces
    }

    @Test
    func `a bar is as tall as its share of the top line, its caches in one order with gaps between`() throws {
        // 10 GB, the line 190 points up.
        let pieces = try self.pieces([
            .homebrew: 2_000_000 / 1024,
            .derivedData: 5_000_000 / 1024,
            .npmCache: 1_000_000 / 1024,
            .swiftpmCache: 1_000_000 / 1024,
            .toolCaches: 1_000_000 / 1024,
        ])
        #expect(pieces.map(\.group) == [
            .cache(.npm), .cache(.xcode), .cache(.swiftPackages), .cache(.homebrew), .cache(.otherTools),
        ])
        #expect(pieces.first?.bottom == 0)
        #expect(try abs(#require(pieces.last).top - 190) < 0.5)
        for (below, above) in zip(pieces, pieces.dropFirst()) {
            #expect(abs(above.bottom - below.top - 1.5) < 0.001)
        }
        #expect(pieces.map(\.isLast) == [false, false, false, false, true])
        #expect(pieces.allSatisfy { $0.bar == 6 })
    }

    @Test
    func `whatever little was cleaned shows, and a sliver of a tall bar gives its room to the others`() throws {
        let lines = try [
            self.record.clean(self.record.ago(3), 1, of: .homebrew),
            self.record.clean(self.record.ago(0), 9000, of: .derivedData),
            self.record.clean(self.record.ago(0), 1, of: .npmCache),
        ]
        let layout = CleanedChartLayout(self.record.summary(lines).bars)
        #expect(layout.pieces.map(\.group) == [.cache(.homebrew), .cache(.xcode)])
        #expect(layout.pieces.map(\.isLast) == [true, true])
        #expect(layout.pieces[0].top == 2)
        // 9.217 of 10 GB, with the megabyte of npm's.
        #expect(abs(layout.pieces[1].top - 175.1235) < 0.001)
        #expect(layout.scale?.amounts == ["10 GB", "5 GB"])
    }

    @Test
    func `with nothing known to have gone there are no bars and no amounts`() throws {
        #expect(CleanedChartLayout(self.record.summary([]).bars).scale == nil)
        let unknown = try CleanedChartLayout(self.record.summary([self.record.clean(self.record.ago(0), nil)]).bars)
        #expect(unknown.scale == nil && unknown.pieces.isEmpty)
    }

    /// 0.62 of a slot, and no wider than 28.
    @Test(arguments: [(.week, 28), (.month, 7.6053), (.quarter, 17.5508)] as [(CleanedPeriod, CGFloat)])
    func `the first bar starts with the lines and the last ends with them, each found from its half of the gap`(
        period: CleanedPeriod,
        barWidth: CGFloat,
    ) {
        let bars = self.record.summary([], over: period).bars
        let layout = CleanedChartLayout(bars)
        #expect(abs(layout.barWidth(in: 368) - barWidth) < 0.001)
        #expect(layout.middle(of: 0, in: 368) == layout.barWidth(in: 368) / 2)
        let end = layout.middle(of: bars.count - 1, in: 368) + layout.barWidth(in: 368) / 2
        #expect(abs(end - 368) < 0.001)
        let step = layout.middle(of: 1, in: 368) - layout.middle(of: 0, in: 368)
        let half = step / 2 - 0.1
        for bar in bars.indices {
            let middle = layout.middle(of: bar, in: 368)
            #expect(layout.bar(at: middle - half, in: 368) == bar)
            #expect(layout.bar(at: middle + half, in: 368) == bar)
        }
        #expect(layout.bar(at: -40, in: 368) == 0)
    }
}
