import Foundation
import PengkiKit
import Testing
@testable import PengkiApp

@Suite("Last scan")
struct LastScanTests {
    private let last: LastScan
    private let date = Date(timeIntervalSince1970: 1_000_000)

    init() throws {
        self.last = try #require(LastScan(store: InMemoryScanStore(), home: "/Users/someone"))
    }

    private func keep(_ rows: [ScanRow]) {
        self.last.keep(rows, date: self.date, extras: nil, android: nil, agents: nil)
    }

    @Test
    func `keeps what was measured, and a cleaned item as found nothing`() throws {
        self.keep([ScanRow(.npmCache, .measured, kilobytes: 64), ScanRow(.homebrew, .cleaned, kilobytes: 32)])
        let saved = try #require(self.last.load())
        #expect(saved.home == "/Users/someone")
        #expect(saved.date == self.date)
        #expect(saved.results.map(\.item) == [.npmCache, .homebrew])
        #expect(saved.results.map(\.kilobytes) == [64, 0])
    }

    @Test
    func `a scan stopped before its end doesn't replace the one kept`() throws {
        self.keep([ScanRow(.npmCache, .measured, kilobytes: 64)])
        self.keep([ScanRow(.npmCache, .measured, kilobytes: 8), ScanRow(.homebrew, .notMeasured, kilobytes: 0)])
        #expect(try #require(self.last.load()).results.map(\.kilobytes) == [64])
    }

    @Test
    func `extras listed again go with the scan kept, and without one nowhere`() throws {
        self.last.update { $0.extras = Extras() }
        #expect(self.last.load() == nil)
        self.keep([ScanRow(.npmCache, .measured, kilobytes: 64)])
        self.last.update { $0.extras = Extras() }
        let saved = try #require(self.last.load())
        #expect(saved.extras == Extras())
        #expect(saved.results.map(\.kilobytes) == [64])
    }
}
