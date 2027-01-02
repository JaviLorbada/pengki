import PengkiKit
import Testing
@testable import PengkiApp

@Suite("Panel ring's bites")
struct PanelCachesBitesTests {
    private let data = ScanRow(.derivedData, .measured, kilobytes: 60)
    private let compiled = ScanRow(.compilationCache, .measured, kilobytes: 40)
    private let npm = ScanRow(.npmCache, .measured, kilobytes: 100)

    private func caches(_ rows: [ScanRow], isCleaning: Bool = true, cleaning: [Item] = []) -> PanelCaches {
        PanelCaches(Tally(ordered: rows, isCleaning: isCleaning), chosen: [.xcode], cleaning: cleaning)
    }

    private func went(_ row: ScanRow) -> ScanRow {
        ScanRow(row.item, .cleaned, kilobytes: row.kilobytes, takenWhole: true)
    }

    @Test
    func `the items of a row go in one run of bites, until the last of them went`() throws {
        let both: [Item] = [.derivedData, .compilationCache]
        let steps = [
            ([self.data.startingClean(of: nil), self.compiled], Int64(30), 0.3),
            ([self.went(self.data), self.compiled], 0, 0.6),
            ([self.went(self.data), self.compiled.startingClean(of: nil)], 20, 0.8),
            ([self.went(self.data), self.went(self.compiled)], 0, 2),
        ]
        for (rows, removed, eaten) in steps {
            let caches = self.caches(rows + [self.npm], cleaning: both)
            let bites = caches.bites { _ in removed * 1024 }
            let bite = try #require(bites.first)
            #expect(bites.count == 1)
            #expect(abs(bite.eaten - eaten) < 0.001)
            #expect(!bite.isPart, "it takes the whole piece")
            #expect(abs(bite.end - 0.5) < 0.001, "in the place it had")
            #expect(caches.slices().first?.eaten == caches.slices().first?.share, "the ring leaves it to the bites")
        }
    }

    @Test
    func `a clean of one item from the window leaves the rest of its row in the ring`() throws {
        let caches = self.caches([self.went(self.data), self.compiled, self.npm])
        let bite = try #require(caches.bites { _ in 0 }.first)
        #expect(bite.isPart)
        #expect(bite.eaten == 2)
        #expect(abs(bite.end - 0.3) < 0.001)
        let slice = try #require(caches.slices().first)
        #expect(abs(slice.eaten - 0.3) < 0.001)
        #expect(abs(slice.share - 0.5) < 0.001)
    }

    @Test
    func `an item the clean couldn't take stays in the ring once it ends`() throws {
        let rows = [self.went(self.data), self.compiled.startingClean(of: nil).finishingClean(with: nil), self.npm]
        let caches = self.caches(rows, isCleaning: false, cleaning: [.derivedData, .compilationCache])
        let bite = try #require(caches.bites { _ in 0 }.first)
        #expect(bite.eaten == 2)
        #expect(bite.isPart)
        #expect(caches.slices().first?.eaten == 0, "the ring closes up")
        #expect((caches.slices().first?.share ?? 0) > 0)
    }

    @Test
    func `what went keeps its place after the clean while the ring waits for the last crumbs`() throws {
        let caches = self.caches([self.went(self.data), self.went(self.compiled), self.npm], isCleaning: false)
        #expect(caches.slices().first?.share == 0)
        let slice = try #require(caches.slices(keepingCleaned: true).first)
        #expect(abs(slice.share - 0.5) < 0.001)
        #expect(slice.eaten == slice.share)
    }

    @Test
    func `nothing is eaten before a clean starts on it`() {
        let caches = self.caches([self.data, self.npm], cleaning: [.derivedData, .npmCache])
        #expect(caches.bites { _ in 0 }.isEmpty)
        #expect(caches.slices().allSatisfy { $0.eaten == 0 })
    }
}
