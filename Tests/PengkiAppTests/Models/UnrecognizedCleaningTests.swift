import PengkiKit
import Testing
@testable import PengkiApp

/// What happens while ticked folders are searched for git repositories, which
/// can take a while: other ticks, other cleans and other questions.
@MainActor
@Suite("Searching ticked folders while something else goes on")
struct UnrecognizedCleaningTests {
    private let notes = UnrecognizedFolder(path: "/w/Notes", isRepository: false)
    private let marks = FakeMarking()
    private let rows: FakeScanRows

    /// Notes ticked, and a search of it that ends once a test says what it found.
    init() {
        self.rows = FakeScanRows([
            ItemResult(
                item: .derivedData,
                paths: ["/w/App-abc"],
                kilobytes: 64,
                location: "/w",
                folderKilobytes: ["/w/App-abc": 64],
                unrecognized: [self.notes],
            ),
            ItemResult(item: .npmCache, paths: ["/n"], kilobytes: 32, location: "/n"),
        ])
        self.marks.folders = [.derivedData: [self.notes]]
    }

    private func cleaning(moveToTrash: Bool = true, apps: FakeRunningApps = FakeRunningApps()) -> CleaningModel {
        CleaningModel(scan: self.rows, marks: self.marks, apps: apps, moveToTrash: moveToTrash)
    }

    /// Presses Clean for the ticked folder, and returns while it is searched.
    private func search(_ cleaning: CleaningModel) async -> Task<Void, Never> {
        let request = Task {
            await cleaning.requestCleanParts(of: .derivedData)
        }
        await Condition { cleaning.isChecking }.met()
        return request
    }

    /// Ends the search, and gives what follows it the time to happen.
    private func endSearch() async {
        self.rows.repositories = [self.notes.path: .notFound]
        await Condition { self.rows.searchesEnded == 1 }.met()
        for _ in 0..<20 {
            await Task.yield()
        }
    }

    @Test
    func `unticking the folder stops the search, so a ticked part can go at once`() async {
        let cleaning = self.cleaning()
        let request = await self.search(cleaning)
        self.marks.folders = [:]
        self.marks.parts = [.derivedData: [.folder("/w/App-abc")]]
        await Condition { !cleaning.isChecking }.met(within: .seconds(5))
        await cleaning.requestCleanParts(of: .derivedData)
        await Condition { self.rows.cleansBegun == 1 && !self.rows.isCleaning }.met()
        #expect(self.rows.cleaner.cleaned == [.derivedData])
        cleaning.stopChecking()
        await request.value
        #expect(cleaning.pendingClean == nil)
    }

    @Test(arguments: [Item.derivedData, .npmCache])
    func `a clean that starts meanwhile stops the search, and nothing is asked once it ends`(item: Item) async {
        let cleaning = self.cleaning()
        let request = await self.search(cleaning)
        await cleaning.requestClean([item])
        await Condition { self.rows.rows[item]?.state == .cleaned && !self.rows.isCleaning }.met()
        await self.endSearch()
        await request.value
        for _ in 0..<20 {
            await Task.yield()
        }
        #expect(cleaning.pendingClean == nil)
        #expect(cleaning.cleanNotice == nil)
        #expect(self.marks.markedFolders(of: .derivedData) == [self.notes], "it can be asked for again")
    }

    @Test
    func `cleaning the item whole before the folder's question can come asks nothing, and says why`() async throws {
        let cleaning = self.cleaning(moveToTrash: false)
        let request = await self.search(cleaning)
        await cleaning.requestClean([.derivedData])
        await Condition { cleaning.pendingClean != nil }.met()
        await self.endSearch()
        try await cleaning.confirmClean(#require(cleaning.pendingClean))
        await request.value
        #expect(self.rows.rows[.derivedData]?.state == .cleaned)
        #expect(cleaning.pendingClean == nil)
        #expect(cleaning.cleanNotice?.title == "The folders you ticked weren't cleaned")
    }

    @Test
    func `a question already open stays, and the folder's comes once it is answered`() async throws {
        let cleaning = self.cleaning(moveToTrash: false)
        let request = await self.search(cleaning)
        await cleaning.requestClean([.npmCache])
        await Condition { cleaning.pendingClean != nil }.met()
        await self.endSearch()
        let open = try #require(cleaning.pendingClean)
        #expect(open.items == [.npmCache])

        await cleaning.confirmClean(open)
        await request.value
        await Condition { cleaning.pendingClean != nil }.met()
        #expect(cleaning.pendingClean?.folders.map(\.name) == ["Notes"])
        #expect(self.rows.cleaner.cleaned == [.npmCache])
    }

    @Test
    func `it waits for the question that follows another's answer too`() async throws {
        let cleaning = self.cleaning(moveToTrash: false, apps: FakeRunningApps([.xcode]))
        let request = await self.search(cleaning)
        await cleaning.requestClean([.derivedData, .npmCache])
        let quit = try #require(cleaning.pendingClean)
        await self.endSearch()
        cleaning.cleanSkippingXcodeItems(quit)
        await Condition { cleaning.pendingClean != nil }.met()
        #expect(cleaning.pendingClean?.items == [.npmCache])

        cleaning.dismissPendingClean()
        await request.value
        await Condition { cleaning.pendingClean != nil }.met()
        #expect(cleaning.pendingClean?.folders.map(\.name) == ["Notes"])
    }

    @Test
    func `the row says it is being cleaned while only folders go`() async throws {
        self.rows.repositories = [self.notes.path: .notFound]
        let cleaning = self.cleaning()
        await cleaning.requestCleanParts(of: .derivedData)
        await Condition { cleaning.pendingClean != nil }.met()
        try await cleaning.confirmClean(#require(cleaning.pendingClean))
        #expect(self.rows.started.map(\.item) == [.derivedData])
        #expect(self.rows.started.first?.kilobytes == 0, "none of what the scan measured")
        #expect(self.rows.rows[.derivedData]?.state == .measured)
        #expect(self.rows.rows[.derivedData]?.kilobytes == 64)
    }
}
