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
            derivedData: DerivedDataBreakdown(otherKilobytes: 2, projects: [DerivedDataProject(
                name: "Atlas/Atlas",
                status: .gone,
                kilobytes: 1,
                folder: "/dd/Atlas",
                workspacePath: "/w/Atlas",
            )]),
        )
        let project = OpenedPart(item: .derivedData, part: .folder("/dd/Atlas"))
        #expect(project.line(in: result) == .folder("/dd/Atlas"))
        #expect(project.note(in: result) == "Opened from Biggest things")
        let rest = OpenedPart(item: .derivedData, part: .folder("/dd/SymbolCache.noindex"))
        #expect(rest.line(in: result) == .other)
        #expect(rest.note(in: result) == "Opened from Biggest things: SymbolCache.noindex")
    }
}
