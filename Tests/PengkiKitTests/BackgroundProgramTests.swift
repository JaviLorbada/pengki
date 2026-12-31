import Foundation
import Testing
@testable import PengkiKit

@Suite("A program macOS runs on its own")
struct BackgroundProgramTests {
    private let home = FakeHome()

    /// An app of macOS's own in the fake home, and its program.
    private func app(_ name: String, hasWindow: Bool) throws -> String {
        let contents = self.home.path("Applications/\(name).app/Contents")
        self.home.mkdir(contents)
        let info: [String: Any] = ["CFBundleIdentifier": "com.example.\(name)", "LSUIElement": !hasWindow]
        try PropertyListSerialization.data(fromPropertyList: info, format: .xml, options: 0)
            .write(to: URL(filePath: "\(contents)/Info.plist"))
        return "\(contents)/MacOS/\(name)"
    }

    @Test
    func `an app someone can quit isn't one, and one without a window or an extension is`() throws {
        let program = BackgroundProgram(applications: self.home.path("Applications"))
        let photos = try self.app("Photos", hasWindow: true)
        #expect(!program.matches(photos))
        #expect(try program.matches(self.app("Assistant", hasWindow: false)))
        #expect(program.matches(photos.replacing("MacOS/Photos", with: "Extensions/Share.appex/Contents/MacOS/Share")))
    }

    @Test
    func `macOS's helpers are, and another maker's app isn't, whatever it says`() throws {
        #expect(BackgroundProgram().matches("/usr/libexec/photolibraryd"))
        #expect(BackgroundProgram().matches("/System/Library/CoreServices/Finder.app/Contents/MacOS/Finder"))
        #expect(try !BackgroundProgram().matches(self.app("Sync", hasWindow: false)))
    }
}
