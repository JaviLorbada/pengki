import PengkiKit
import Testing
@testable import PengkiApp

@MainActor
@Suite("Marks")
struct MarksModelTests {
    /// Four measured items, DerivedData the biggest and npm's cache the smallest.
    private let scan = FakeScanResults([
        ItemResult(.derivedData, kilobytes: 256),
        ItemResult(.swiftpmCache, kilobytes: 192),
        ItemResult(.toolCaches, kilobytes: 128),
        ItemResult(.npmCache, kilobytes: 16),
    ])

    @Test
    func `a new scan unticks everything, items and parts`() {
        let marks = MarksModel(scan: self.scan)
        marks.markAll(in: nil)
        marks.setMarked(.compilationCache, of: .derivedData, true)
        marks.reset()
        #expect(marks.marked.isEmpty)
        #expect(marks.markedParts(of: .derivedData).isEmpty)
    }

    @Test
    func `an item measured again keeps the ticks of what it still lists`() {
        let gone = UnrecognizedFolder(path: "/w/Gone", isRepository: false)
        let left = UnrecognizedFolder(path: "/w/Left", isRepository: false)
        let marks = MarksModel(scan: self.scan)
        for folder in [gone, left] {
            marks.setMarked(folder, of: .derivedData, true)
        }
        for part in [ItemPart.compilationCache, .other, .folder("/w/Gone-abc")] {
            marks.setMarked(part, of: .derivedData, true)
        }
        marks.setMarked(.folder("/n"), of: .npmCache, true)
        marks.markAll(in: nil)

        self.scan.tally = Tally(measured: [
            ItemResult(item: .derivedData, paths: ["/w"], kilobytes: 8, location: "/w", unrecognized: [left]),
            ItemResult(.toolCaches, kilobytes: 0),
        ])
        marks.measuredAgain(.derivedData)
        marks.measuredAgain(.toolCaches)
        #expect(marks.markedFolders(of: .derivedData) == [left])
        #expect(marks.markedParts(of: .derivedData) == [.compilationCache, .other])
        #expect(marks.markedParts(of: .npmCache) == [.folder("/n")], "it wasn't measured again")
        #expect(marks.marked == [.derivedData, .swiftpmCache, .npmCache])
    }

    @Test
    func `a clean of what is ticked leaves a part only when others are and it isn't`() {
        let marks = MarksModel(scan: self.scan)
        #expect(!marks.leaves(.other, of: .derivedData), "nothing is ticked, so Clean takes the item")
        marks.setMarked(.compilationCache, of: .derivedData, true)
        #expect(marks.leaves(.other, of: .derivedData))
        #expect(!marks.leaves(.compilationCache, of: .derivedData))

        marks.reset()
        marks.setMarked(UnrecognizedFolder(path: "/w/App", isRepository: false), of: .derivedData, true)
        #expect(marks.leaves(.other, of: .derivedData), "a folder Xcode didn't make")
    }

    @Test
    func `a clean of the whole item leaves a folder that just changed until it is ticked`() {
        let builds = RecentBuilds()
        let marks = MarksModel(scan: FakeScanResults([builds.result()]))
        #expect(marks.leaves(.folder(builds.recent), of: .swiftpmBuilds))
        #expect(!marks.leaves(.folder(builds.settled), of: .swiftpmBuilds))
        marks.setMarked(.folder(builds.recent), of: .swiftpmBuilds, true)
        #expect(!marks.leaves(.folder(builds.recent), of: .swiftpmBuilds))
    }

    @Test
    func `toggling an item ticks it, toggling it again unticks it`() {
        let marks = MarksModel(scan: self.scan)
        marks.toggle(.npmCache)
        #expect(marks.marked == [.npmCache])
        marks.toggle(.npmCache)
        #expect(marks.marked.isEmpty)
    }

    @Test
    func `toggling an item with nothing to clean leaves it unticked`() {
        let marks = MarksModel(scan: FakeScanResults([ItemResult(.npmCache, kilobytes: 0)]))
        marks.toggle(.npmCache)
        marks.toggle(.derivedData)
        #expect(marks.marked.isEmpty)
    }

    @Test
    func `Mark All ticks everything with something to clean, and Mark None nothing`() {
        let marks = MarksModel(scan: self.scan)
        marks.markAll(in: nil)
        #expect(marks.marked == [.derivedData, .swiftpmCache, .toolCaches, .npmCache])
        #expect(marks.markedRows(in: nil).map(\.item) == [.derivedData, .swiftpmCache, .toolCaches, .npmCache])
        marks.markNone(in: nil)
        #expect(marks.marked.isEmpty)
        #expect(marks.markedRows(in: nil).isEmpty)
    }

    @Test
    func `with one cache on show, Mark All and Mark None leave the others' marks alone`() {
        self.scan.tally = Tally(measured: self.scan.tally.rows.compactMap(\.result) + [
            ItemResult(.swiftpmBuilds, kilobytes: 8),
            ItemResult(.sourcePackages, kilobytes: 0),
        ])
        let marks = MarksModel(scan: self.scan)
        marks.setMarked(.npmCache, true)
        marks.markAll(in: .swiftPackages)
        #expect(marks.marked == [.npmCache, .swiftpmCache, .swiftpmBuilds])
        #expect(marks.markedRows(in: .swiftPackages).map(\.item) == [.swiftpmCache, .swiftpmBuilds])
        #expect(marks.markedRows(in: .homebrew).isEmpty)
        #expect(marks.markedRows(in: nil).count == 3)
        marks.markNone(in: .swiftPackages)
        #expect(marks.marked == [.npmCache])
    }

    @Test
    func `what was cleaned can't stay ticked, item or part`() {
        let marks = MarksModel(scan: self.scan)
        marks.markAll(in: nil)
        marks.cleaned(.derivedData)
        #expect(!marks.marked.contains(.derivedData))

        marks.setMarked(.compilationCache, of: .derivedData, true)
        marks.setMarked(.folder("/dd/Atlas-abc"), of: .derivedData, true)
        marks.cleaned([.compilationCache], of: .derivedData)
        #expect(marks.markedParts(of: .derivedData) == [.folder("/dd/Atlas-abc")])
        marks.setMarked(.folder("/dd/Atlas-abc"), of: .derivedData, false)
        #expect(marks.markedParts(of: .derivedData).isEmpty)
    }

    @Test
    func `toggling a part ticks it, unticks it, and waits while a scan or a clean runs`() {
        let marks = MarksModel(scan: self.scan)
        #expect(marks.canTickParts)
        marks.toggle(.compilationCache, of: .derivedData)
        #expect(marks.markedParts(of: .derivedData) == [.compilationCache])
        marks.toggle(.compilationCache, of: .derivedData)
        #expect(marks.markedParts(of: .derivedData).isEmpty)

        self.scan.statusFacts.isScanning = true
        #expect(!marks.canTickParts)
        marks.toggle(.compilationCache, of: .derivedData)
        #expect(marks.markedParts(of: .derivedData).isEmpty)

        self.scan.statusFacts.isScanning = false
        self.scan.isCleaning = true
        #expect(!marks.canTickParts)
        marks.toggle(.compilationCache, of: .derivedData)
        #expect(marks.markedParts(of: .derivedData).isEmpty)
    }

    @Test
    func `a folder Xcode didn't make is ticked only by its own tick, and a new scan unticks it`() {
        let marks = MarksModel(scan: self.scan)
        let folder = UnrecognizedFolder(path: "/w/Notes", isRepository: false)
        marks.markAll(in: nil)
        marks.setMarked(.derivedData, true)
        marks.setMarked(.other, of: .derivedData, true)
        #expect(marks.markedFolders(of: .derivedData).isEmpty)

        marks.toggle(folder, of: .derivedData)
        #expect(marks.markedFolders(of: .derivedData) == [folder])
        #expect(marks.markedParts(of: .derivedData) == [.other])
        marks.toggle(folder, of: .derivedData)
        #expect(marks.markedFolders(of: .derivedData).isEmpty)

        marks.setMarked(folder, of: .derivedData, true)
        marks.reset()
        #expect(marks.markedFolders(of: .derivedData).isEmpty)
    }

    @Test
    func `a folder Pengki never cleans is never ticked`() {
        let marks = MarksModel(scan: self.scan)
        let archives = UnrecognizedFolder(path: "/w/Archives", isRepository: false, protection: .archives)
        marks.toggle(archives, of: .derivedData)
        #expect(marks.markedFolders(of: .derivedData).isEmpty)
        marks.setMarked(archives, of: .derivedData, true)
        #expect(marks.markedFolders(of: .derivedData).isEmpty)
    }
}
