import Foundation
import Testing
@testable import PengkiKit

@Suite("What a folder holds, as far as it could be listed")
struct FolderListingTests {
    private let home = FakeHome()

    @Test
    func `one that is there is listed whole, and so is an empty one`() {
        let folder = self.home.path("Notes")
        self.home.mkdir(folder)
        #expect(FileSystem.listing(folder).names == [])
        #expect(FileSystem.listing(folder).isWhole)

        self.home.write("\(folder)/.hidden", "")
        self.home.mkdir("\(folder)/Old")
        #expect(FileSystem.listing(folder).names.sorted() == [".hidden", "Old"])
        #expect(FileSystem.listing(folder).isWhole)
    }

    @Test
    func `one that is gone, or is a file, holds nothing, and that is known`() {
        self.home.write(self.home.path("file"), "")
        for path in ["Gone", "Gone/Inside", "file", "file/Inside"] {
            #expect(FileSystem.listing(self.home.path(path)).names == [])
            #expect(FileSystem.listing(self.home.path(path)).isWhole)
        }
    }

    @Test
    func `one that can't be opened isn't listed whole, nor is one in it`() throws {
        let folder = self.home.path("Notes")
        self.home.mkdir("\(folder)/Old")
        try FileManager.default.setAttributes([.posixPermissions: 0], ofItemAtPath: folder)
        #expect(!FileSystem.listing(folder).isWhole)
        #expect(!FileSystem.listing("\(folder)/Old").isWhole)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: folder)
    }
}
