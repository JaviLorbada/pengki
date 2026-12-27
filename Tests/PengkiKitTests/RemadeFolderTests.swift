import Foundation
import Testing
@testable import PengkiKit

@Suite("A folder made again")
struct RemadeFolderTests {
    private let home = FakeHome()
    /// The home folder with its links resolved, as a scan has it.
    private let root: String

    init() throws {
        self.root = try #require(FileSystem.physicalDirectory(self.home.home))
    }

    /// Makes `path` again, and lets go of it; whether it could.
    private func makes(_ path: String) -> Bool {
        RemadeFolder(path) != nil
    }

    @Test
    func `it isn't made through a link in its parent's place`() {
        self.home.mkdir("\(self.root)/Elsewhere")
        self.home.symlink("\(self.root)/Elsewhere", at: "\(self.root)/Xcode")

        #expect(!self.makes("\(self.root)/Xcode/DerivedData"))
        #expect(!self.home.exists("\(self.root)/Elsewhere/DerivedData"))
        // Only the link was in the way.
        #expect(self.makes("\(self.root)/Elsewhere/DerivedData"))
    }

    @Test
    func `it is removed where it was made, not through a link put there since`() throws {
        let xcode = "\(self.root)/Xcode"
        self.home.mkdir(xcode)
        self.home.mkdir("\(self.root)/Elsewhere/DerivedData")
        let folder = RemadeFolder("\(xcode)/DerivedData")
        #expect(self.home.isDirectory("\(xcode)/DerivedData"))
        try FileManager.default.moveItem(atPath: xcode, toPath: "\(self.root)/Moved")
        self.home.symlink("\(self.root)/Elsewhere", at: xcode)

        folder?.removeIfEmpty()
        #expect(!self.home.exists("\(self.root)/Moved/DerivedData"))
        #expect(self.home.isDirectory("\(self.root)/Elsewhere/DerivedData"))
    }

    @Test
    func `it stays once something is inside it`() {
        let path = "\(self.root)/DerivedData"
        let folder = RemadeFolder(path)
        #expect(self.home.isDirectory(path))
        self.home.touch("\(path)/theirs")

        folder?.removeIfEmpty()
        #expect(self.home.isFile("\(path)/theirs"))
    }

    @Test
    func `another folder that took its place since stays`() throws {
        let path = "\(self.root)/DerivedData"
        let folder = RemadeFolder(path)
        try FileManager.default.moveItem(atPath: path, toPath: "\(self.root)/Renamed")
        self.home.mkdir(path)

        folder?.removeIfEmpty()
        #expect(self.home.isDirectory(path))
        #expect(self.home.isDirectory("\(self.root)/Renamed"))
    }

    @Test
    func `no one else can open it, as the one before may have been private`() throws {
        let path = "\(self.root)/DerivedData"
        #expect(self.makes(path))
        let permissions = try FileManager.default.attributesOfItem(atPath: path)[.posixPermissions] as? Int
        #expect(permissions == 0o700)
    }
}
