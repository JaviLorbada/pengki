import Testing
@testable import PengkiKit

@Suite("Names a program made up")
struct MachineNameTests {
    @Test(arguments: [
        ("795E9F3F-EC77-4677-B4B3-6DE46DE1437F", true), ("0a1b2c3d4e5f6071", true), ("202612310915", true),
        ("Atlas", false), ("2026", false), ("20261231", false), ("facade", false), ("", false),
    ])
    func `a UUID, a hash and a long number say nothing, and a year or a date does`(_ name: String, _ isMade: Bool) {
        #expect(name.isMachineName == isMade)
    }
}
