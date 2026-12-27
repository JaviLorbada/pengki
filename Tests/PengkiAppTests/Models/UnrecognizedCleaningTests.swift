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

    @Test
    func `unticking the folder stops the search, so a ticked part can go at once`() async {
        let cleaning = self.cleaning()
        let request = await self.search(cleaning)
        self.marks.folders = [:]
        self.marks.parts = [.derivedData: [.folder("/w/App-abc")]]
        await Condition { !cleaning.isChecking }.met(within: .seconds(5))
        await cleaning.requestCleanParts(of: .derivedData)
        await Condition { self.rows.cleaner.cleaned == [.derivedData] }.met(within: .seconds(5))
        cleaning.stopChecking()
        await request.value
        #expect(cleaning.pendingClean == nil)
    }
}
