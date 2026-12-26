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
    func `nothing starts ticked, however big`() {
        let marks = MarksModel(scan: self.scan)
        #expect(marks.marked.isEmpty)
        #expect(marks.markedRows.isEmpty)
        #expect(marks.markedKilobytes == 0)
    }

    @Test
    func `a new scan unticks everything, items and parts`() {
        let marks = MarksModel(scan: self.scan)
        marks.markAll()
        marks.setMarked(.compilationCache, of: .derivedData, true)
        marks.reset()
        #expect(marks.marked.isEmpty)
        #expect(marks.markedParts(of: .derivedData).isEmpty)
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
        marks.markAll()
        #expect(marks.marked == [.derivedData, .swiftpmCache, .toolCaches, .npmCache])
        #expect(marks.markedKilobytes == 256 + 192 + 128 + 16)
        #expect(marks.markedRows.map(\.item) == [.derivedData, .swiftpmCache, .toolCaches, .npmCache])
        marks.markNone()
        #expect(marks.marked.isEmpty)
        #expect(marks.markedRows.isEmpty)
    }

    @Test
    func `what was cleaned can't stay ticked, item or part`() {
        let marks = MarksModel(scan: self.scan)
        marks.markAll()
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
        marks.markAll()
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
        marks.setMarked(archives, of: .derivedData, true)
        #expect(marks.markedFolders(of: .derivedData).isEmpty)
    }
}
