import PengkiKit
import Testing
@testable import PengkiApp

@Suite("Reveal menu")
struct RevealMenuTests {
    @Test
    func `build folders go by their project, largest first, and ties keep the scan's order`() {
        let paths = ["/w/a/Atlas/.build", "/w/b/Atlas/.build", "/w/kite-1/.build", "/w/web/.build"]
        let result = ItemResult(
            item: .swiftpmBuilds,
            paths: paths,
            kilobytes: 7,
            location: "",
            folderKilobytes: [paths[0]: 1, paths[1]: 4, paths[2]: 1, paths[3]: 1],
        )
        let menu = RevealMenu(result) { "~" + $0 }
        #expect(menu.choices.map(\.name) == ["b/Atlas", "a/Atlas", "kite-1", "web"])
        #expect(menu.choices.map(\.path) == [paths[1], paths[0], paths[2], paths[3]])
        #expect(menu.choices.first?.place == "~/w/b/Atlas/.build")
    }

    @Test
    func `any other item's folders go by their own name, in the scan's order`() {
        let result = ItemResult(
            item: .toolCaches,
            paths: ["/Users/someone/.cache/uv", "/Users/someone/Library/Caches/pip"],
            kilobytes: 2,
            location: "",
        )
        #expect(RevealMenu(result) { $0 }.choices.map(\.name) == ["uv", "pip"])
    }
}
