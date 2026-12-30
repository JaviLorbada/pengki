import CoreGraphics
import PengkiKit
import Testing
@testable import PengkiApp

@MainActor
@Suite("Settings' Items tab")
struct ItemSettingsViewTests {
    /// The page as wide as Settings gets at its narrowest, and as tall as it
    /// needs, so every row is laid out.
    private func page() -> AccessibilityTree {
        AccessibilityTree(
            ItemSettingsView().environment(models: FakeApp().app()),
            width: SettingsLayout.width,
            height: 1400,
        )
    }

    @Test
    func `every item says what it is under its name, on one line at the narrowest`() throws {
        let texts = self.page().all.filter { $0.role == "AXStaticText" }
        for item in Item.allCases {
            let name = try #require(texts.first { $0.value == item.name }, "\(item)")
            let summary = try #require(texts.first { $0.value == item.summary }, "\(item)")
            #expect(summary.frame.minX == name.frame.minX, "\(item)")
            #expect(summary.frame.maxY <= name.frame.minY, "\(item) has it below, not beside")
            // The line's letters are smaller than the name's: two lines of them are taller.
            #expect(summary.frame.height <= name.frame.height, "\(item) takes a second line")
        }
    }

    @Test
    func `the page says what its switches do before the first one`() throws {
        let all = self.page().all
        let sentence = try #require(all.firstIndex { $0.value.hasPrefix("Pengki looks for what is on") })
        let first = try #require(all.firstIndex { $0.role == "AXCheckBox" })
        #expect(sentence < first)
    }
}
