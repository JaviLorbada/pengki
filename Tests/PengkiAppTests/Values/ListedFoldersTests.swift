import PengkiKit
import Testing
@testable import PengkiApp

@Suite("The folders Pengki lists already")
struct ListedFoldersTests {
    @Test
    func `every screen's folders are left out of the look, a cache's from the last scan too`() {
        let agent = AgentTool(name: "Atlas", parts: [AgentPart(kind: .history, paths: ["/a/history"], kilobytes: 9)])
        var waiting = ScanRow(item: .homebrew)
        waiting.previous = ItemResult(item: .homebrew, paths: ["/brew"], kilobytes: 5, location: "")
        let npm = ItemResult(item: .npmCache, paths: ["/n1", "/n2"], kilobytes: 5, location: "")
        let paths = ListedFolders(
            rows: [waiting, ScanRow(item: .npmCache, state: .measured, result: npm)],
            extras: sampleExtras,
            android: sampleAndroid,
            agents: [agent],
            home: "/Users/someone",
        ).paths
        #expect(paths.isSuperset(of: ["/brew", "/n1", "/n2", "/a/history"]))
        #expect(paths.isSuperset(of: sampleExtras.xcodes.map(\.path) + sampleExtras.worktrees.map(\.path)))
        #expect(paths.isSuperset(of: sampleAndroid.all.map(\.path)))
        #expect(paths.isSuperset(of: [
            "/Users/someone/Library/Developer/CoreSimulator/Devices", "/Library/Developer/CoreSimulator",
        ]))
    }

    @Test
    func `with nothing listed nothing is left out, so nothing big goes unsaid`() {
        #expect(ListedFolders(rows: [], extras: nil, android: nil, agents: nil, home: "/Users/someone").paths.isEmpty)
    }
}
