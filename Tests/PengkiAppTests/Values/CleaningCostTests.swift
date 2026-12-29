import PengkiKit
import Testing
@testable import PengkiApp

@Suite("Cleaning cost")
struct CleaningCostTests {
    private func items(_ cost: CleaningCost) -> Set<Item> {
        Set(Item.allCases.filter { $0.cleaningCost == cost })
    }

    @Test
    func `old versions and what can't run leave nothing to redo`() {
        #expect(self.items(.nothing) == [.simulators, .homebrew])
    }

    @Test
    func `what a build or a device makes Xcode write rebuilds`() {
        #expect(self.items(.rebuild) == [
            .derivedData, .compilationCache, .deviceInstalls, .deviceSupport, .swiftpmBuilds, .xcodeBuilds,
            .gradleBuilds, .cargoBuilds,
        ])
    }

    @Test(arguments: [Item.derivedData, .swiftpmBuilds, .xcodeBuilds])
    func `a build that holds package checkouts says where they come back from`(item: Item) {
        #expect(item.whatHappens.hasSuffix(
            "Swift packages come back from the SwiftPM cache, or from the internet if they aren't in it.",
        ))
    }

    @Test
    func `packages and tools' caches download again`() {
        #expect(self.items(.download) == [
            .swiftpmCache, .sourcePackages, .cocoapodsPods, .nodeModules, .npmCache, .toolCaches,
        ])
    }

    @Test
    func `each cost says what comes next in few words`() {
        #expect(CleaningCost.allCases.map(\.text) == ["nothing to redo", "rebuilds", "downloads again"])
    }
}
