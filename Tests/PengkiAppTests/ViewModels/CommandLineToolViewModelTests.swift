import Foundation
import Testing
@testable import PengkiApp

@MainActor
@Suite("Settings' command line tool")
struct CommandLineToolViewModelTests {
    @Test
    func `Install links the tool, and Remove takes the link away`() {
        let link = FakeToolLink()
        let tool = CommandLineToolViewModel(toolLink: link)
        tool.refresh()
        #expect(tool.status == .notLinked)

        tool.install()
        #expect(tool.status == .linked)
        tool.remove()
        #expect(tool.status == .notLinked)
        #expect(link.asked == [true, false])
    }

    @Test
    func `a link changed outside the app shows once Settings reads it again`() {
        let link = FakeToolLink()
        let tool = CommandLineToolViewModel(toolLink: link)
        tool.refresh()

        link.status = .taken(destination: "/opt/homebrew/Cellar/pengki")
        tool.refresh()
        #expect(tool.status == .taken(destination: "/opt/homebrew/Cellar/pengki"))
    }

    @Test
    func `macOS refusing the change says why until the next one`() {
        let link = FakeToolLink()
        link.refusal = NSError(domain: "", code: 1, userInfo: [NSLocalizedDescriptionKey: "Permission denied"])
        let tool = CommandLineToolViewModel(toolLink: link)
        tool.refresh()
        tool.install()
        #expect(tool.status == .notLinked)
        #expect(tool.error == "The command line tool didn't change: Permission denied")

        link.refusal = nil
        tool.install()
        #expect(tool.status == .linked)
        #expect(tool.error == nil)
    }
}
