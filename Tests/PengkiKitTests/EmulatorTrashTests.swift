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

    /// An engine whose Trash refuses `refuses`, and won't give `keeps` back.
    private func engine(
        refuses: String? = nil,
        keeps: String? = nil,
        afterEach: @escaping @Sendable (String) -> Void = { _ in },
    ) throws -> Engine {
        var tools = self.mac.tools.tools
        tools.trash = HalfwayTrash(
            trash: FolderTrash(folder: self.mac.tools.trashFolder),
            refuses: refuses,
            keeps: keeps,
            afterEach: afterEach,
        )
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
        guard case let .stayed(warning, _) = removal else {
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
        guard case var .moved(parts) = await engine.moveToTrash(entry) else {
            Issue.record("It stayed")
            return
        }

        #expect(self.names() == ["Tablet.avd", "Tablet.ini"])
        #expect(self.trashed == ["Pixel.avd", "Pixel.ini"])
        #expect(await engine.putBack(&parts).failed.isEmpty)
        #expect(self.names() == self.all && parts.isEmpty && self.trashed.isEmpty)
        #expect(self.home.isFile("\(self.avd)/Pixel.avd/userdata.img"))
    }

    @Test(arguments: ["Pixel.avd", "Pixel.ini"])
    func `when one of the two can't go, both stay`(refused: String) async throws {
        let entry = try await self.pixel()
        try await self.expectStays(self.engine(refuses: refused).moveToTrash(entry), refused, "some of it is in use.")
        #expect(self.names() == self.all && self.trashed.isEmpty)
    }

    @Test
    func `an ini that can't come back either is said, with where it is, and can be put back later`() async throws {
        let entry = try await self.pixel()
        let removal = try await self.engine(refuses: "Pixel.avd", keeps: "Pixel.ini").moveToTrash(entry)
        self.expectStays(removal, "Pixel.ini couldn't be put back", "~/.Trash/Pixel.ini")
        #expect(self.names() == ["Pixel.avd", "Tablet.avd", "Tablet.ini"])
        guard case var .stayed(_, left) = removal else {
            return
        }

        #expect(try await self.engine().putBack(&left).failed.isEmpty)
        #expect(self.names() == self.all && left.isEmpty && self.trashed.isEmpty)
    }

    @Test
    func `when one of the two can't come back, neither does, until both can`() async throws {
        let entry = try await self.pixel()
        let engine = try self.engine()
        guard case var .moved(parts) = await engine.moveToTrash(entry) else {
            Issue.record("It stayed")
            return
        }

        self.home.write("\(entry.path)/userdata.img", "a new one")
        let outcome = await engine.putBack(&parts)
        #expect(outcome == PutBackOutcome(failed: [entry.path], replaced: [entry.path]))
        #expect(self.names() == ["Pixel.avd", "Tablet.avd", "Tablet.ini"])
        #expect(self.trashed == ["Pixel.avd", "Pixel.ini"] && parts.count == 2)

        try FileManager.default.removeItem(atPath: entry.path)
        #expect(await engine.putBack(&parts).failed.isEmpty)
        #expect(self.names() == self.all && parts.isEmpty)
    }

    @Test(arguments: [true, false])
    func `when their folder becomes a link halfway, nothing goes from where it leads`(isBack: Bool) async throws {
        let entry = try await self.pixel()
        let avd = self.avd
        let moved = self.home.path("Moved")
        let others = self.home.path("Others")
        self.home.write("\(others)/Pixel.avd/userdata.img", "another")
        self.home.write("\(others)/Pixel.ini", "path=\(others)/Pixel.avd\n")
        // Back, right as the folder can't follow its file.
        let halfway = try self.engine(keeps: "Pixel.avd") { path in
            if path.hasSuffix(isBack ? "Pixel.avd" : "Pixel.ini") {
                try? FileManager.default.moveItem(atPath: avd, toPath: moved)
                try? FileManager.default.createSymbolicLink(atPath: avd, withDestinationPath: others)
            }
        }
        if isBack, case var .moved(parts) = try await self.engine().moveToTrash(entry) {
            _ = await halfway.putBack(&parts)
        } else {
            _ = await halfway.moveToTrash(entry)
        }

        #expect(FileSystem.childNames(others).sorted() == ["Pixel.avd", "Pixel.ini"])
        #expect(self.trashed == [isBack ? "Pixel.avd" : "Pixel.ini"])
    }

    @Test(arguments: ["Pixel.avd", "Pixel.ini"])
    func `once one of the two left the Trash, neither comes back`(gone: String) async throws {
        let entry = try await self.pixel()
        let engine = try self.engine()
        guard case var .moved(parts) = await engine.moveToTrash(entry) else {
            Issue.record("It stayed")
            return
        }

        try FileManager.default.removeItem(atPath: "\(self.mac.tools.trashFolder)/\(gone)")
        let missing = ["\(FileSystem.dirname(entry.path))/\(gone)"]
        #expect(await engine.putBack(&parts) == PutBackOutcome(failed: missing, missing: missing))
        #expect(self.names() == ["Tablet.avd", "Tablet.ini"])
        // Its folder can still be taken out of the Trash by hand.
        #expect(parts.count == (gone == "Pixel.avd" ? 0 : 2))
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
    func `when their folder can't be listed, its ini still goes with it`() async throws {
        let entry = try await self.pixel()
        try FileManager.default.setAttributes([.posixPermissions: 0o300], ofItemAtPath: self.avd)
        let removal = try await self.engine().moveToTrash(entry)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: self.avd)
        #expect(self.trashed == ["Pixel.avd", "Pixel.ini"], "\(removal)")
    }

    @Test
    func `an ini by any name goes by its relative path, also when ~/.android/avd is a link`() async throws {
        self.home.symlink(self.home.fill(self.home.path("AndroidAVDs")), at: self.avd)
        let ini = "path=/nowhere/Pixel.avd\npath.rel=avd/Pixel.avd\n"
        let entry = try await self.pixel(ini: ini)
        self.home.write("\(self.avd)/Renamed.ini", ini)
        let removal = try await self.engine().moveToTrash(entry)
        #expect(self.trashed == ["Pixel.avd", "Pixel.ini", "Renamed.ini"], "\(removal)")
    }

    @Test(arguments: ["link", "closed", "folder"])
    func `an ini nobody can read goes as it is, but not a folder by its name`(kind: String) async throws {
        let entry = try await self.pixel()
        let ini = "\(self.avd)/Pixel.ini"
        try FileManager.default.removeItem(atPath: ini)
        switch kind {
        case "link":
            // To another emulator's, which stays.
            self.home.symlink("\(self.avd)/Tablet.ini", at: ini)
        case "folder":
            self.home.fill(ini)
        default:
            FileManager.default.createFile(atPath: ini, contents: nil, attributes: [.posixPermissions: 0])
        }
        _ = try await self.engine().moveToTrash(entry)
        #expect(self.trashed == (kind == "folder" ? ["Pixel.avd"] : ["Pixel.avd", "Pixel.ini"]))
    }

    @Test(arguments: ["Big", "Big/Other.avd"])
    func `an ini that may start an emulator nobody can look at stays`(closed: String) async throws {
        let entry = try await self.pixel()
        self.home.fill(self.home.path("Big/Other.avd"))
        self.home.write("\(self.avd)/Other.ini", "path=\(self.home.path("Big/Other.avd"))\npath.rel=avd/Pixel.avd\n")
        try FileManager.default.setAttributes([.posixPermissions: 0], ofItemAtPath: self.home.path(closed))
        _ = try await self.engine().moveToTrash(entry)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: self.home.path(closed))
        #expect(self.trashed == ["Pixel.avd", "Pixel.ini"])
    }

    @Test(arguments: ["link", "closed", "not text"])
    func `an ini that can't be read, or is a link, comes back as it is`(kind: String) async throws {
        let entry = try await self.pixel()
        let ini = "\(self.avd)/Pixel.ini"
        let isLink = kind == "link"
        if isLink {
            // To another emulator's, which stays.
            try FileManager.default.removeItem(atPath: ini)
            self.home.symlink("\(self.avd)/Tablet.ini", at: ini)
        } else if kind == "closed" {
            try FileManager.default.setAttributes([.posixPermissions: 0], ofItemAtPath: ini)
        } else {
            try Data([0xFF, 0x0A]).write(to: URL(filePath: ini))
        }
        let engine = try self.engine()
        guard case var .moved(parts) = await engine.moveToTrash(entry) else {
            Issue.record("It stayed")
            return
        }

        #expect(self.names() == ["Tablet.avd", "Tablet.ini"])
        #expect(await engine.putBack(&parts).failed.isEmpty)
        #expect(self.names() == self.all && self.trashed.isEmpty)
        #expect(self.home.isSymlink(ini) == isLink && FileSystem.isUnreadable(ini) == (kind == "closed"))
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
