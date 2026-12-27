import Foundation
import Testing
@testable import PengkiApp

@MainActor
@Suite("The links to the tool and the skill")
struct AppLinkTests {
    private let temp = TemporaryHome()

    private var link: String {
        "\(self.temp.path)/.local/bin/pengki"
    }

    /// Where the link points; nil without one.
    private var destination: String? {
        try? FileManager.default.destinationOfSymbolicLink(atPath: self.link)
    }

    /// A bundle in `folder` carrying the tool, and the tool's path.
    private func app(_ name: String = "Pengki.app", in folder: String = "Applications") throws -> (URL, tool: String) {
        let bundle = URL(fileURLWithPath: "\(self.temp.root)/\(folder)/\(name)")
        let helpers = "\(self.temp.root)/\(folder)/\(name)/Contents/Helpers"
        FileManager.default.makeFolder(helpers)
        FileManager.default.createFile(
            atPath: "\(helpers)/pengki",
            contents: nil,
            attributes: [.posixPermissions: 0o755],
        )
        return (bundle, "\(helpers)/pengki")
    }

    private func toolLink(_ bundle: URL) -> AppLink {
        AppLink(.tool, home: self.temp.path, bundle: bundle)
    }

    @Test
    func `links to the tool inside the app, making the folder, and takes the link away again`() throws {
        let (bundle, tool) = try self.app()
        let toolLink = self.toolLink(bundle)
        #expect(toolLink.status == .notLinked)

        try toolLink.link()
        #expect(toolLink.status == .linked)
        #expect(self.destination == tool)

        try toolLink.unlink()
        #expect(toolLink.status == .notLinked)
        #expect(self.destination == nil)
        #expect(FileManager.default.fileExists(atPath: tool), "only the link goes")
    }

    @Test
    func `leaves alone a file called pengki that something else put there`() throws {
        let toolLink = try self.toolLink(self.app().0)
        FileManager.default.makeFolder("\(self.temp.path)/.local/bin")
        try "mine".write(toFile: self.link, atomically: true, encoding: .utf8)
        #expect(toolLink.status == .taken(destination: nil))

        try toolLink.link()
        try toolLink.unlink()
        #expect(try String(contentsOfFile: self.link, encoding: .utf8) == "mine")
    }

    @Test(arguments: [("Pengki.app", "Pengki Dev.app"), ("Pengki Dev.app", "Pengki.app")])
    func `Pengki and Pengki Dev each leave the other's link alone, even a broken one`(
        owner: String,
        other: String,
    ) throws {
        let (owning, tool) = try self.app(owner)
        try self.toolLink(owning).link()
        let toolLink = try self.toolLink(self.app(other).0)

        for ownerIsThere in [true, false] {
            if !ownerIsThere {
                try FileManager.default.removeItem(at: owning)
            }
            #expect(toolLink.status == (ownerIsThere ? .taken(destination: tool) : .broken(destination: tool)))
            try toolLink.link()
            try toolLink.unlink()
            #expect(self.destination == tool)
        }
    }

    @Test
    func `once the app has moved, replaces the link it left behind, but not one to another copy still there`() throws {
        let (downloaded, oldTool) = try self.app(in: "Downloads")
        try self.toolLink(downloaded).link()
        let (moved, tool) = try self.app()
        let toolLink = self.toolLink(moved)
        #expect(toolLink.status == .taken(destination: oldTool))

        try FileManager.default.removeItem(at: downloaded)
        #expect(toolLink.status == .leftBehind)
        try toolLink.link()
        #expect(self.destination == tool)
    }

    @Test
    func `a relative link that works stays, though it leads nowhere from the app's own folder`() throws {
        // Made by hand, from ~/.local/bin to a Pengki in the home folder's own Applications.
        let (_, tool) = try self.app(in: "home/Applications")
        FileManager.default.makeFolder("\(self.temp.path)/.local/bin")
        let relative = "../../Applications/Pengki.app/Contents/Helpers/pengki"
        try FileManager.default.createSymbolicLink(atPath: self.link, withDestinationPath: relative)
        try #require(URL(fileURLWithPath: self.link).resolvingSymlinksInPath() == URL(fileURLWithPath: tool)
            .resolvingSymlinksInPath())

        let toolLink = try self.toolLink(self.app().0)
        #expect(toolLink.status == .taken(destination: relative))
        try toolLink.link()
        #expect(self.destination == relative)
    }

    @Test
    func `once the app has another name, its old link stays, and is called broken`() throws {
        let (bundle, tool) = try self.app()
        try self.toolLink(bundle).link()
        try FileManager.default.removeItem(at: bundle)
        let toolLink = try self.toolLink(self.app("Pengki 2.app").0)
        #expect(toolLink.status == .broken(destination: tool))
        try toolLink.link()
        #expect(self.destination == tool)
    }

    @Test
    func `an app moved while it's open says that, not that it lacks the tool`() throws {
        let (bundle, tool) = try self.app()
        let toolLink = self.toolLink(bundle)
        try toolLink.link()
        try FileManager.default.moveItem(atPath: bundle.path, toPath: "\(self.temp.root)/Pengki.app")
        #expect(toolLink.status == .appMoved)
        try toolLink.link()
        try toolLink.unlink()
        #expect(self.destination == tool)
    }

    @Test
    func `a folder it can't look in never counts as a free name`() throws {
        let bin = "\(self.temp.path)/.local/bin"
        FileManager.default.makeFolder(bin)
        try FileManager.default.setAttributes([.posixPermissions: 0], ofItemAtPath: bin)
        defer {
            try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: bin)
        }
        #expect(try self.toolLink(self.app().0).status == .unreadable)
    }

    @Test
    func `a link to an app in a folder it can't look in isn't called broken, and stays`() throws {
        let (hidden, tool) = try self.app(in: "Private")
        try self.toolLink(hidden).link()
        let folder = "\(self.temp.root)/Private"
        try FileManager.default.setAttributes([.posixPermissions: 0], ofItemAtPath: folder)
        defer {
            try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: folder)
        }
        let toolLink = try self.toolLink(self.app().0)
        #expect(toolLink.status == .taken(destination: tool))
        try toolLink.link()
        #expect(self.destination == tool)
    }

    @Test
    func `links nothing from a build without the tool, or from where macOS runs a downloaded copy`() throws {
        FileManager.default.makeFolder("\(self.temp.root)/.build/release")
        let bare = self.toolLink(URL(fileURLWithPath: "\(self.temp.root)/.build/release"))
        #expect(bare.status == .notInApp)
        let translocated = try self.toolLink(self.app(in: "AppTranslocation/0A1B/d").0)
        #expect(translocated.status == .appNotInPlace)

        try bare.link()
        try translocated.link()
        #expect(self.destination == nil)
    }

    @Test
    func `a tool that can't run isn't one to link`() throws {
        let (bundle, tool) = try self.app()
        try FileManager.default.setAttributes([.posixPermissions: 0o644], ofItemAtPath: tool)
        let toolLink = self.toolLink(bundle)
        #expect(toolLink.status == .notInApp)
        try toolLink.link()
        #expect(self.destination == nil)
    }

    @Test
    func `says so when macOS refuses the link`() throws {
        let toolLink = try self.toolLink(self.app().0)
        // A file where the folder should go.
        try "".write(toFile: "\(self.temp.path)/.local", atomically: true, encoding: .utf8)
        #expect(throws: (any Error).self) {
            try toolLink.link()
        }
    }

    @Test
    func `links the skill folder into an agent's skills folder, where Pengki Dev leaves Pengki's link alone`() throws {
        let (released, dev) = try (self.app().0, self.app("Pengki Dev.app").0)
        let skill = "\(released.path(percentEncoded: false))/Contents/Resources/skills/pengki"
        FileManager.default.makeFolder(skill)
        FileManager.default.makeFolder("\(dev.path(percentEncoded: false))/Contents/Resources/skills/pengki")
        let link = AppLink(.skill(for: .codex), home: self.temp.path, bundle: released)
        try link.link()
        let path = "\(self.temp.path)/.agents/skills/pengki"
        #expect(try FileManager.default.destinationOfSymbolicLink(atPath: path) == skill)

        let devLink = AppLink(.skill(for: .codex), home: self.temp.path, bundle: dev)
        #expect(devLink.status == .taken(destination: skill))
        try devLink.link()
        try devLink.unlink()
        #expect(try FileManager.default.destinationOfSymbolicLink(atPath: path) == skill)

        try link.unlink()
        #expect(link.status == .notLinked)
        #expect(FileManager.default.fileExists(atPath: skill), "only the link goes")
    }
}
