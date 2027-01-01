import Foundation
import Testing
@testable import PengkiKit

@Suite("What the question before an emulator goes says")
struct EmulatorUseTests {
    private let mac = FakeMac()

    /// Makes `Pixel.avd`, with a `Pixel.ini` that leads to `folder`, and asks.
    private func use(leadingTo folder: String? = nil, name: String = "Pixel") async throws -> EmulatorUse {
        let avd = self.mac.home.path(".android/avd")
        self.mac.home.write("\(avd)/Pixel.avd/userdata.img", "photos")
        self.mac.home.write("\(avd)/\(name).ini", "path=\(folder ?? "\(avd)/Pixel.avd")\n")
        let engine = try Engine(
            config: ScanConfig.fromEnvironment(self.mac.home.environment),
            tools: self.mac.tools.tools,
        )
        return try await engine.emulatorUse(#require(engine.android().emulators.first))
    }

    @Test(arguments: [(["Pixel"], true), (["Tablet"], false), (nil, nil)] as [(Set<String>?, Bool?)])
    func `it runs, doesn't, or can't be told`(running: Set<String>?, isRunning: Bool?) async throws {
        self.mac.tools.runningEmulators = running
        #expect(try await self.use() == EmulatorUse(isRunning: isRunning))
    }

    @Test
    func `it is asked about by the name it starts by`() async throws {
        self.mac.tools.runningEmulators = ["Renamed"]
        #expect(try await self.use(name: "Renamed") == EmulatorUse(isRunning: true))
    }

    @Test
    func `a file with its name that starts another one is said, and that one running isn't this one`() async throws {
        self.mac.tools.runningEmulators = ["Pixel"]
        let there = self.mac.home.fill(self.mac.home.outside("Pixel.avd"))
        for (folder, isThere) in [(there, true), ("/Volumes/Gone/Pixel.avd", false)] {
            let other = OtherEmulatorStart(file: "Pixel.ini", folder: folder, isThere: isThere)
            #expect(try await self.use(leadingTo: folder) == EmulatorUse(isRunning: false, otherStart: other))
        }
    }

    @Test(arguments: [".android/avd/Pixel.avd", "nowhere"])
    func `the folder named is the one that is there and isn't this one`(first: String) async throws {
        self.mac.home.fill(self.mac.home.outside("Pixel.avd"))
        let use = try await self.use(leadingTo: "\(self.mac.home.path(first))\npath.rel=../../Pixel.avd")
        #expect(use.otherStart?.folder?.hasSuffix(".android/../../Pixel.avd") == true)
        #expect(use.otherStart?.isThere == true)
    }

    @Test
    func `a file that is a link is said, and asked about by its name`() async throws {
        self.mac.tools.runningEmulators = ["Pixel"]
        _ = try await self.use()
        let ini = self.mac.home.path(".android/avd/Pixel.ini")
        try FileManager.default.removeItem(atPath: ini)
        self.mac.home.symlink(self.mac.home.path("nowhere"), at: ini)
        let engine = try Engine(
            config: ScanConfig.fromEnvironment(self.mac.home.environment),
            tools: self.mac.tools.tools,
        )
        let entry = try #require(await engine.android().emulators.first)
        #expect(await engine.emulatorUse(entry) == EmulatorUse(isRunning: true, unclearFile: "Pixel.ini"))
    }

    @Test
    func `a folder that can't be listed is said, and leaves whether it runs open`() async throws {
        self.mac.tools.runningEmulators = []
        _ = try await self.use()
        let engine = try Engine(
            config: ScanConfig.fromEnvironment(self.mac.home.environment),
            tools: self.mac.tools.tools,
        )
        let entry = try #require(await engine.android().emulators.first)
        let mode = {
            try FileManager.default.setAttributes(
                [.posixPermissions: $0],
                ofItemAtPath: self.mac.home.path(".android/avd"),
            )
        }
        try mode(0o300)
        let use = await engine.emulatorUse(entry)
        try mode(0o755)
        #expect(use == EmulatorUse(isRunning: nil, closedFolder: FileSystem.dirname(entry.path)))
    }

    @Test(arguments: [(Int32(0), true), (1, false), (2, nil)] as [(Int32, Bool?)])
    func `pgrep's answer is taken as it is`(status: Int32, isRunning: Bool?) async {
        let runner = RecordingRunner(output: "", status: status)
        #expect(await PgrepEmulators(runner: runner).isRunning("Pixel") == isRunning)
    }

    @Test(arguments: [
        ("/sdk/qemu-system-aarch64 -netdelay none -avd Pixel_8.1 -no-audio", true),
        ("/my sdk/qemu-system-x86_64-headless @Pixel_8.1", true),
        ("/sdk/qemu-system-aarch64 -avd Pixel_8.1_Pro", false),
        ("/sdk/qemu-system-aarch64 -avd Pixel_8x1", false),
        ("vim -avd Pixel_8.1", false),
    ])
    func `it looks for the emulator's own process, by its whole name`(command: String, matches: Bool) async throws {
        let runner = RecordingRunner(output: "")
        _ = await PgrepEmulators(runner: runner).isRunning("Pixel_8.1")
        let pattern = try #require(runner.calls.first?.last)
        #expect(try command.contains(Regex(pattern)) == matches)
    }
}
