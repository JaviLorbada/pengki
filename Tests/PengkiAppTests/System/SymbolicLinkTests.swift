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
    func `removing a link that is gone says so`() {
        #expect(throws: POSIXError.self) {
            try SymbolicLink(path: self.path).remove(leadingTo: "/a/skill")
        }
    }
}
