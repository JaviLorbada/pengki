import PengkiKit
import Testing
@testable import PengkiApp

@Suite("What the inspector points out")
struct PointedOutTests {
    private let atlas = "/w/Atlas"

    /// Where the folder is pointed out in `item`, which holds it and another.
    private func pointedOut(
        in item: Item,
        folders: [String: Int64]? = nil,
        derivedData: DerivedDataBreakdown? = nil,
        kept: [KeptFolder]? = nil,
    ) -> PointedOut.List? {
        let result = ItemResult(
            item: item,
            paths: [self.atlas, "/w/Kite"],
            kilobytes: 2,
            location: "",
            derivedData: derivedData,
            folderKilobytes: folders,
            kept: kept,
        )
        let opened = OpenedPart(item: item, part: .folder(self.atlas))
        return PointedOut(opened, in: ScanRow(item: item, state: .measured, result: result))?.list
    }

    @Test
    func `a folder is on one list only, the one that says the most of it`() {
        let folders: [String: Int64] = [self.atlas: 1, "/w/Kite": 1]
        let kept = [KeptFolder(path: self.atlas, repository: self.atlas, kilobytes: 1)]
        #expect(self.pointedOut(in: .toolCaches) == .paths)
        #expect(self.pointedOut(in: .swiftpmBuilds, folders: folders) == .parts)
        #expect(self.pointedOut(in: .swiftpmBuilds, folders: folders, kept: kept) == .kept)
        #expect(self.pointedOut(in: .swiftpmBuilds, kept: kept) == .kept, "an older scan, without sizes")
        let rest = DerivedDataBreakdown(otherKilobytes: 1, otherFolders: [self.atlas: 1])
        #expect(self.pointedOut(in: .derivedData, derivedData: rest) == .parts, "a custom location")
        #expect(self.pointedOut(in: .derivedData, derivedData: rest, kept: kept) == .kept)
        let other = [KeptFolder(path: "/w/Kite", repository: "/w/Kite", kilobytes: 1)]
        let both = DerivedDataBreakdown(otherKilobytes: 2, otherFolders: folders)
        #expect(self.pointedOut(in: .derivedData, derivedData: both, kept: other) == .parts)
    }

    @Test(arguments: [nil, "/w/Tool"])
    func `a folder that just changed is on the list of the others, with a repository too`(repository: String?) {
        let builds = RecentBuilds()
        let result = builds.result(settled: 0, repository: repository)
        let opened = OpenedPart(item: .swiftpmBuilds, part: .folder(builds.recent))
        #expect(PointedOut(opened, in: ScanRow(item: .swiftpmBuilds, state: .measured, result: result))?.list == .parts)
    }

    @Test
    func `only that part's line on that list is pointed out`() throws {
        let result = ItemResult(item: .toolCaches, paths: [self.atlas], kilobytes: 1, location: "")
        let row = ScanRow(item: .toolCaches, state: .measured, result: result)
        let pointedOut = try #require(PointedOut(OpenedPart(item: .toolCaches, part: .folder(self.atlas)), in: row))
        #expect(pointedOut.isLine(.folder(self.atlas), of: .paths))
        #expect(!pointedOut.isLine(.folder(self.atlas), of: .parts))
        #expect(!pointedOut.isLine(.folder("/w/Kite"), of: .paths))
        #expect(!pointedOut.isLine(nil, of: .paths))
    }
}
