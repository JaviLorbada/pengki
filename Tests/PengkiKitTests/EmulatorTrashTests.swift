import Foundation
import Testing
@testable import PengkiKit

@Suite("Moving an emulator to the Trash")
struct EmulatorTrashTests {
    private let mac = FakeMac()
    private var home: FakeHome {
        self.mac.home
    }

    private var avd: String {
        self.home.path(".android/avd")
    }

    private var trashed: [String] {
        FileSystem.childNames(self.mac.tools.trashFolder).sorted()
    }

    /// An engine whose Trash refuses `refuses`.
    private func engine(refuses: String? = nil) throws -> Engine {
        var tools = self.mac.tools.tools
        tools.trash = HalfwayTrash(trash: FolderTrash(folder: self.mac.tools.trashFolder), refuses: refuses)
        return try Engine(config: ScanConfig.fromEnvironment(self.home.environment), tools: tools)
    }

    /// Makes an emulator, with a `Pixel.ini` that says `ini`, and gives its row.
    private func pixel(ini: String? = nil) async throws -> AndroidEntry {
        self.home.write("\(self.avd)/Pixel.avd/userdata.img", "photos")
        self.home.write("\(self.avd)/Pixel.ini", ini ?? "path=\(self.avd)/Pixel.avd\npath.rel=avd/Pixel.avd\n")
        self.home.write("\(self.avd)/Tablet.avd/userdata.img", "notes")
        self.home.write("\(self.avd)/Tablet.ini", "path=\(self.avd)/Tablet.avd\n")
        return try #require(await self.engine().android().emulators.first { $0.title == "Pixel" })
    }

    private func names() -> [String] {
        FileSystem.childNames(self.avd).sorted()
    }

    private let all = ["Pixel.avd", "Pixel.ini", "Tablet.avd", "Tablet.ini"]

    private func expectStays(_ removal: AndroidRemoval, _ reasons: String...) {
        guard case let .stayed(warning) = removal else {
            Issue.record("It went: \(removal)")
            return
        }

        for reason in reasons {
            #expect(warning.contains(reason))
        }
    }

    @Test
    func `its folder and its ini go together, and come back together`() async throws {
        let entry = try await self.pixel()
        let engine = try self.engine()
        guard case let .moved(parts) = await engine.moveToTrash(entry) else {
            Issue.record("It stayed")
            return
        }

        #expect(self.names() == ["Tablet.avd", "Tablet.ini"])
        #expect(self.trashed == ["Pixel.avd", "Pixel.ini"])
        #expect(await engine.putBack(parts).failed.isEmpty)
        #expect(self.names() == self.all && self.trashed.isEmpty)
        #expect(self.home.isFile("\(self.avd)/Pixel.avd/userdata.img"))
    }

    @Test(arguments: ["Pixel.avd", "Pixel.ini"])
    func `when one of the two can't go, both stay`(refused: String) async throws {
        let entry = try await self.pixel()
        try await self.expectStays(self.engine(refuses: refused).moveToTrash(entry), refused, "some of it is in use.")
        #expect(self.names() == self.all && self.trashed.isEmpty)
    }

    @Test(arguments: ["Elsewhere/Pixel.avd", "Gone/Pixel.avd", "../outside/Pixel.avd"])
    func `an ini that leads to another folder stays, and so does that folder`(place: String) async throws {
        let other = place.hasPrefix("..") ? self.home.outside("Pixel.avd") : self.home.path(place)
        if !place.hasPrefix("Gone") {
            self.home.write("\(other)/userdata.img", "another")
        }
        let entry = try await self.pixel(ini: "path=\(other)\n")
        guard case .moved = try await self.engine().moveToTrash(entry) else {
            Issue.record("It stayed")
            return
        }

        #expect(self.trashed == ["Pixel.avd"])
        #expect(self.names() == ["Pixel.ini", "Tablet.avd", "Tablet.ini"])
        #expect(self.home.isFile("\(other)/userdata.img") == !place.hasPrefix("Gone"))
    }

    @Test
    func `an ini by another name goes when it starts this one, by its relative path too`() async throws {
        let entry = try await self.pixel()
        self.home.write("\(self.avd)/Renamed.ini", "path=/nowhere/Pixel.avd\npath.rel=avd/Pixel.avd\n")
        _ = try await self.engine().moveToTrash(entry)
        #expect(self.trashed == ["Pixel.avd", "Pixel.ini", "Renamed.ini"])
    }

    @Test
    func `when their folder can't be listed, its ini still goes with it`() async throws {
        let entry = try await self.pixel()
        let files = FileManager.default
        try files.setAttributes([.posixPermissions: 0o300], ofItemAtPath: self.avd)
        let removal = try await self.engine().moveToTrash(entry)
        try files.setAttributes([.posixPermissions: 0o755], ofItemAtPath: self.avd)
        #expect(self.trashed == ["Pixel.avd", "Pixel.ini"], "\(removal)")
    }

    @Test
    func `when ~/.android/avd is a link, a relative path still starts in ~/.android`() async throws {
        self.home.symlink(self.home.fill(self.home.path("AndroidAVDs")), at: self.avd)
        let entry = try await self.pixel(ini: "path=/nowhere/Pixel.avd\npath.rel=avd/Pixel.avd\n")
        let removal = try await self.engine().moveToTrash(entry)
        #expect(self.trashed == ["Pixel.avd", "Pixel.ini"], "\(removal)")
    }

    @Test(arguments: [true, false])
    func `an ini that can't be read, or is a link, goes and comes back as it is`(isLink: Bool) async throws {
        let entry = try await self.pixel()
        let ini = "\(self.avd)/Pixel.ini"
        if isLink {
            // To another emulator's, which stays.
            try FileManager.default.removeItem(atPath: ini)
            self.home.symlink("\(self.avd)/Tablet.ini", at: ini)
        } else {
            try FileManager.default.setAttributes([.posixPermissions: 0], ofItemAtPath: ini)
        }
        let engine = try self.engine()
        guard case let .moved(parts) = await engine.moveToTrash(entry) else {
            Issue.record("It stayed")
            return
        }

        #expect(self.names() == ["Tablet.avd", "Tablet.ini"])
        #expect(await engine.putBack(parts).failed.isEmpty)
        #expect(self.names() == self.all && self.trashed.isEmpty)
        #expect(self.home.isSymlink(ini) == isLink && FileSystem.isUnreadable(ini) != isLink)
    }

    @Test
    func `only an emulator's folder goes as one, and cleaning everything leaves it`() async throws {
        let entry = try await self.pixel()
        // Resolved, as a row's path is, so only the folder itself is in doubt.
        for path in ["\(FileSystem.dirname(entry.path))/notes", "\(entry.path)/snapshots.avd"] {
            self.home.fill(path)
            let other = AndroidEntry(kind: .emulator, path: path, title: "", kilobytes: 0)
            try await self.expectStays(self.engine().moveToTrash(other), "it changed since the scan")
        }
        _ = await self.mac.pengki(["--run", "--yes"])
        #expect(self.names() == self.all + ["notes"])
    }
}
