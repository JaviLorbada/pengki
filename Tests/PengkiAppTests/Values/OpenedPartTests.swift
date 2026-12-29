import PengkiKit
import Testing
@testable import PengkiApp

@Suite("Opened part")
struct OpenedPartTests {
    @Test
    func `a folder in DerivedData's rest is on the line for the rest, which names it`() {
        let result = ItemResult(
            item: .derivedData,
            paths: ["/dd"],
            kilobytes: 3,
            location: "",
            derivedData: DerivedDataBreakdown(
                otherKilobytes: 2,
                otherFolders: ["/dd/SymbolCache.noindex": 2],
                projects: [DerivedDataProject(
                    name: "Atlas/Atlas",
                    status: .gone,
                    kilobytes: 1,
                    folder: "/dd/Atlas",
                    workspacePath: "/w/Atlas",
                )],
            ),
        )
        let project = OpenedPart(item: .derivedData, part: .folder("/dd/Atlas"))
        #expect(project.line(in: result) == .folder("/dd/Atlas"))
        #expect(project.note(on: .folder("/dd/Atlas")) == "Opened from Biggest things")
        let rest = OpenedPart(item: .derivedData, part: .folder("/dd/SymbolCache.noindex"))
        #expect(rest.line(in: result) == .other)
        #expect(rest.note(on: .other) == "Opened from Biggest things: SymbolCache.noindex")
    }

    @Test
    func `a scan that didn't list DerivedData's rest puts no folder there, only the rest as a whole`() {
        let result = ItemResult(
            item: .derivedData,
            paths: ["/dd"],
            kilobytes: 2,
            location: "",
            derivedData: DerivedDataBreakdown(otherKilobytes: 2),
        )
        #expect(OpenedPart(item: .derivedData, part: .folder("/dd/Atlas")).line(in: result) == nil)
        #expect(OpenedPart(item: .derivedData, part: .other).line(in: result) == .other)
        #expect(OpenedPart(item: .derivedData, part: .moduleCache).line(in: result) == nil)
    }

    @Test(arguments: [Item.toolCaches, .swiftpmBuilds])
    func `a folder of any other item has a line until it is gone`(item: Item) {
        let part = ItemPart.folder("/w/kite/.build")
        let result = ItemResult(
            item: item,
            paths: ["/w/kite/.build", "/w/site/.build"],
            kilobytes: 2,
            location: "",
            folderKilobytes: ["/w/kite/.build": 1, "/w/site/.build": 1],
        )
        let opened = OpenedPart(item: item, part: part)
        #expect(opened.line(in: result) == part)
        #expect(opened.line(in: result.removing([part])) == nil)
    }
}
