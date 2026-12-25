import CoreGraphics // swiftlint:disable:this unused_import - the file's only source of CGFloat
import Testing
@testable import PengkiApp

@MainActor
@Suite("The Command Line tab")
struct CommandLineSettingsTests {
    private let fake = FakeApp()

    private func tab() -> AccessibilityTree {
        AccessibilityTree(
            CommandLineSettingsView().environment(models: self.fake.app()),
            width: SettingsLayout.width,
            height: SettingsLayout.idealHeight,
        )
    }

    @Test
    func `Install links the tool, then the tab offers Remove and the line for the PATH`() throws {
        let tab = self.tab()
        let pathLine = #"export PATH="$HOME/.local/bin:$PATH""#
        #expect(!tab.all.contains { $0.value == pathLine })

        try #require(tab.all.first { $0.label == "Install" }).press()
        #expect(self.fake.toolLink.asked == [true])
        #expect(tab.all.contains { $0.label == "Remove" })
        #expect(tab.all.contains { $0.value == pathLine })
    }

    @Test
    func `lists the coding agents on the Mac, each with Install for its skill`() throws {
        self.fake.skillLinks.agents = [.codex]
        let tab = self.tab()
        #expect(!tab.all.contains { $0.label == "Install for Claude Code" })

        try #require(tab.all.first { $0.label == "Install for Codex" }).press()
        #expect(self.fake.skillLinks.links[.codex]?.asked == [true])
        #expect(tab.all.contains { $0.label == "Remove for Codex" })
    }
}
