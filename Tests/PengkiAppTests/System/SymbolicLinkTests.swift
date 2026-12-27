import Foundation
import Testing
@testable import PengkiApp

@MainActor
@Suite("A symbolic link")
struct SymbolicLinkTests {
    private let temp = TemporaryHome()

    @Test
    func `removing a link never takes a folder that got its place meanwhile`() {
        let folder = "\(self.temp.path)/pengki"
        FileManager.default.makeFolder(folder)
        FileManager.default.createFile(atPath: "\(folder)/SKILL.md", contents: nil)
        #expect(throws: (any Error).self) {
            try SymbolicLink(path: folder).remove()
        }
        #expect(FileManager.default.fileExists(atPath: "\(folder)/SKILL.md"))
    }
}
