import Foundation
import Testing
@testable import PengkiApp

@MainActor
@Suite("A symbolic link")
struct SymbolicLinkTests {
    private let temp = TemporaryHome()

    private var path: String {
        "\(self.temp.path)/pengki"
    }

    /// The names in the link's folder: nothing set aside may stay.
    private var names: [String] {
        get throws {
            try FileManager.default.contentsOfDirectory(atPath: self.temp.path)
        }
    }

    @Test
    func `removing a link takes it away, and leaves nothing beside it`() throws {
        try FileManager.default.createSymbolicLink(atPath: self.path, withDestinationPath: "/a/skill")
        try SymbolicLink(path: self.path).remove(leadingTo: "/a/skill")
        #expect(try self.names.isEmpty)
    }

    @Test
    func `removing a link never takes a folder that got its place meanwhile`() throws {
        FileManager.default.makeFolder(self.path)
        FileManager.default.createFile(atPath: "\(self.path)/SKILL.md", contents: nil)
        try SymbolicLink(path: self.path).remove(leadingTo: "/a/skill")
        #expect(FileManager.default.fileExists(atPath: "\(self.path)/SKILL.md"))
        #expect(try self.names == ["pengki"])
    }

    @Test
    func `removing a link never takes a file that got its place meanwhile`() throws {
        try "mine".write(toFile: self.path, atomically: true, encoding: .utf8)
        try SymbolicLink(path: self.path).remove(leadingTo: "/a/skill")
        #expect(try String(contentsOfFile: self.path, encoding: .utf8) == "mine")
        #expect(try self.names == ["pengki"])
    }

    @Test
    func `removing a link never takes another link that got its place meanwhile`() throws {
        try FileManager.default.createSymbolicLink(atPath: self.path, withDestinationPath: "/another/skill")
        let link = SymbolicLink(path: self.path)
        try link.remove(leadingTo: "/a/skill")
        #expect(link.destination == "/another/skill")
        #expect(try self.names == ["pengki"])
    }

    @Test
    func `what can't go back since its name was taken again stays where it was set aside, and the error says where`(
    ) throws {
        let aside = "\(self.path).aside"
        try "first".write(toFile: aside, atomically: true, encoding: .utf8)
        try "second".write(toFile: self.path, atomically: true, encoding: .utf8)
        let error = #expect(throws: SetAsideError(path: aside)) {
            try SymbolicLink(path: self.path).putBack(aside)
        }
        #expect(error?.localizedDescription.contains(aside) == true)
        #expect(try String(contentsOfFile: aside, encoding: .utf8) == "first")
        #expect(try String(contentsOfFile: self.path, encoding: .utf8) == "second")
    }

    @Test
    func `what macOS won't let go back stays where it was set aside, and the error says where`() throws {
        let aside = "\(self.path).aside"
        try "mine".write(toFile: aside, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o555], ofItemAtPath: self.temp.path)
        defer {
            try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: self.temp.path)
        }
        #expect(throws: SetAsideError(path: aside)) {
            try SymbolicLink(path: self.path).putBack(aside)
        }
        #expect(try self.names == ["pengki.aside"])
    }

    @Test
    func `removing a link that is gone says so`() {
        #expect(throws: POSIXError.self) {
            try SymbolicLink(path: self.path).remove(leadingTo: "/a/skill")
        }
    }
}
