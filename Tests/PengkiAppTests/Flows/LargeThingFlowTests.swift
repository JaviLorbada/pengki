import Foundation
import PengkiKit
import Testing
@testable import PengkiApp

/// One big thing from the look to the Trash and back, with the kit's engine on
/// a fake home whose Trash is a folder beside it.
@MainActor
@Suite("Removing a big thing no other screen lists")
struct LargeThingFlowTests {
    private let fake = FakeApp()

    private func engine() throws -> Engine {
        var config = ScanConfig.fromEnvironment(self.fake.environment())
        config.largeThingKilobytes = 100
        var tools = Tools.unavailable
        tools.trash = FolderTrash(folder: "\(self.fake.home.root)/Trash")
        return try Engine(config: config, dependencies: Dependencies(tools: tools))
    }

    @Test
    func `only the one picked goes, the record has it, and Put Back returns it`() async throws {
        let trip = "\(self.fake.home.path)/Work/Trip"
        self.fake.write(300, to: "Work/Trip/assets")
        self.fake.write(200, to: "Work/Trip/.git")
        let other = self.fake.write(200, to: "Movies/Other")
        let source = try FakeWholeMacGiver(self.engine())
        let model = LargeThingsModel(source: source, apps: FakeAppFinder())
        model.look(besides: [])
        await Condition { model.look == .ended }.met()
        let removal = BigThingRemoval(large: model, listings: FakeListings())
        let found = try #require(model.found.first { $0.name == "Trip" })

        await removal.ask(about: found)
        let asked = try #require(removal.asked)
        #expect(asked.question.cautions.first?.contains("git repository") == true)
        #expect(FileManager.default.fileExists(atPath: trip), "nothing goes before the yes")

        await removal.confirm(asked)
        #expect(!FileManager.default.fileExists(atPath: trip))
        #expect(FileManager.default.fileExists(atPath: other))
        #expect(removal.problem == nil)
        let inTrash = model.found.filter(\.isInTrash)
        let trashed = try #require(inTrash.first)
        #expect(source.lines.map(\.change) == [500])

        await removal.putBack(trashed)
        #expect(FileManager.default.fileExists(atPath: "\(trip)/assets/blob"))
        #expect(model.found.allSatisfy { !$0.isInTrash })
        #expect(source.lines.map(\.change) == [500, -500])
    }
}
