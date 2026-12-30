import Foundation
import Testing
@testable import PengkiKit

struct SimulatorRemovalTests {
    @Test(arguments: [
        (Simulator.DeviceSet.default, "5B0C5E2A-0D7E-4F7B-8C9A-3E1F2A4B6C8D", [] as [String]?),
        (.previews, "8E6A4C2B-7D5F-4E3A-B1C9-2F4D6E8A0B1C", ["--set", "previews"]),
        (.testing, "4A6C8E0B-2D4F-4A6C-8E0B-2D4F6A8C0E2B", ["--set", "testing"]),
        (.default, "all", nil),
        (.default, "unavailable", nil),
        (.default, "--help", nil),
        (.default, "79CDB9F9-4BD5-4272-A90E-ADDD1FB2A156", nil), // Booted since it was listed.
        (.default, "8E6A4C2B-7D5F-4E3A-B1C9-2F4D6E8A0B1C", nil), // In previews.
    ], [Simulator.Action.delete, .erase])
    func `deletes or erases only a shut-down device in its own set`(
        device: (Simulator.DeviceSet, String, [String]?), action: Simulator.Action,
    ) async throws {
        let (set, id, setArguments) = device
        let mac = FakeMac()
        mac.tools.stubRuntimes()
        mac.tools.stubDeviceSets()
        let simulator = self.simulator(id, in: set)
        let done = try await mac.engine().perform(action, on: simulator)
        #expect(done == (setArguments == nil ? .failed : .done))
        guard let setArguments else {
            #expect(!mac.tools.log.calls.contains { $0.contains(" \(action.rawValue) ") || $0.contains(" shutdown ") })
            return
        }

        let prefix = ["xcrun", "simctl"] + setArguments
        let command = prefix + [action.rawValue, id]
        #expect(mac.tools.log.calls == [
            (prefix + ["list", "devices", "-j"]).joined(separator: " "),
            command.joined(separator: " "),
        ])
        let runner = RecordingRunner(output: "")
        let udid = try #require(UUID(uuidString: id))
        #expect(await LiveSimctlClient(runner: runner).perform(action, on: udid, in: set))
        #expect(runner.calls == [command])
    }

    @Test
    func `deletes each shut-down device in a list and counts them`() async throws {
        let mac = FakeMac()
        mac.tools.stubRuntimes()
        mac.tools.stubDeviceSets()
        let previews = "8E6A4C2B-7D5F-4E3A-B1C9-2F4D6E8A0B1C"
        let testing = "4A6C8E0B-2D4F-4A6C-8E0B-2D4F6A8C0E2B"
        let simulators = [
            self.simulator(previews, in: .previews),
            self.simulator(testing, in: .testing),
            self.simulator(testing, in: .previews), // Not in that set.
        ]
        #expect(try await mac.engine().perform(.delete, on: simulators) == 2)
        #expect(mac.tools.log.calls.filter { $0.contains(" delete ") } == [
            "xcrun simctl --set previews delete \(previews)",
            "xcrun simctl --set testing delete \(testing)",
        ])
    }

    @Test(arguments: [Simulator.Action.delete, .erase])
    func `shuts a running device down first, and checks it did`(action: Simulator.Action) async throws {
        let mac = FakeMac()
        mac.tools.stubRuntimes()
        let listed = Fixture("simctl-devices.json").text
        mac.tools.simctl.devicesOnceShutDown = Data(listed.replacing("Booted", with: "Shutdown").utf8)
        let booted = self.simulator(self.booted, in: .default, state: "Booted")
        #expect(try await mac.engine().perform(action, on: booted) == .done)
        #expect(mac.tools.log.calls == [
            "xcrun simctl list devices -j",
            "xcrun simctl shutdown \(self.booted)",
            "xcrun simctl list devices -j",
            "xcrun simctl \(action.rawValue) \(self.booted)",
        ])
        let runner = RecordingRunner(output: "")
        let udid = try #require(UUID(uuidString: self.booted))
        #expect(await LiveSimctlClient(runner: runner).shutDown(udid, in: .testing))
        #expect(runner.calls == [["xcrun", "simctl", "--set", "testing", "shutdown", self.booted]])
    }

    @Test(arguments: [false, true])
    func `deletes nothing when a running device can't be shut down`(simctlSaysItDid: Bool) async throws {
        let mac = FakeMac()
        mac.tools.stubRuntimes()
        // simctl reports success, and still lists it as booted.
        mac.tools.simctl.devicesOnceShutDown = simctlSaysItDid ? Fixture("simctl-devices.json").data : nil
        let booted = self.simulator(self.booted, in: .default, state: "Booted")
        #expect(try await mac.engine().perform(.delete, on: booted) == .stillRunning)
        #expect(!mac.tools.log.calls.contains { $0.contains(" delete ") })
    }

    @Test
    func `deletes a device that was running and has shut down since`() async throws {
        let mac = FakeMac()
        mac.tools.stubRuntimes()
        let id = "5B0C5E2A-0D7E-4F7B-8C9A-3E1F2A4B6C8D"
        let booted = self.simulator(id, in: .default, state: "Booted")
        #expect(try await mac.engine().perform(.delete, on: booted) == .done)
        #expect(!mac.tools.log.calls.contains { $0.contains(" shutdown ") })
    }

    /// The one the fixture lists as booted.
    private let booted = "79CDB9F9-4BD5-4272-A90E-ADDD1FB2A156"

    private func simulator(_ id: String, in set: Simulator.DeviceSet, state: String = "Shutdown") -> Simulator {
        Simulator(
            id: id,
            name: "iPhone",
            runtime: "iOS 27",
            state: state,
            kilobytes: 1,
            lastUsedDay: nil,
            daysSinceUsed: nil,
            deviceSet: set,
            isAvailable: true,
        )
    }
}
