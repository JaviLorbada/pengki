import Testing
@testable import PengkiKit

@Suite("File system")
struct FileSystemTests {
    /// The last ones have a combining accent after a slash: Swift takes the two
    /// for one character, and the disk takes them for two.
    @Test(arguments: [
        ("/Code/App/build", "/Code/App", "build"),
        ("/Code//App//", "/Code", "App"),
        ("/Code", "/", "Code"),
        ("//", "/", "/"),
        ("App", ".", "App"),
        ("", ".", ""),
        ("/Code/\u{301}App", "/Code", "\u{301}App"),
        ("/Code/\u{301}App/build", "/Code/\u{301}App", "build"),
        ("/\u{301}App", "/", "\u{301}App"),
        ("/Code/\u{301}/", "/Code", "\u{301}"),
    ])
    func `a path is split at its last slash, whatever follows it`(path: String, parent: String, name: String) {
        #expect(FileSystem.dirname(path).bytesEqual(parent))
        #expect(FileSystem.basename(path).bytesEqual(name))
    }

    @Test
    func `a missing folder is resolved through its parent when its name starts with an accent`() throws {
        let home = FakeHome()
        home.symlink(home.projects, at: home.path("Link"))
        let real = try #require(FileSystem.physicalDirectory(home.projects))
        #expect(FileSystem.resolved(home.path("Link/\u{301}Gone")).bytesEqual("\(real)/\u{301}Gone"))
    }
}
