import PengkiKit
import Testing
@testable import PengkiApp

@Suite("Item copy")
struct ItemCopyTests {
    @Test
    func `build folders' short names say they are folders`() {
        #expect(Item.nodeModules.shortName == "node_modules folders")
        #expect(Item.cocoapodsPods.shortName == "Pods folders")
        #expect(Item.cargoBuilds.shortName == "Cargo target folders")
    }
}
