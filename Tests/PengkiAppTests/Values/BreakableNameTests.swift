import SwiftUI
import Testing
@testable import PengkiApp

@Suite("Where a name breaks")
struct BreakableNameTests {
    /// Its pieces, as a line could end after each.
    private func pieces(_ name: String) -> [String] {
        BreakableName(name).text.split(separator: "\u{200B}").map(String.init)
    }

    @Test
    func `a long word breaks where its parts meet`() {
        #expect(self.pieces("com.example.customerportal.staging")
            == ["com.", "example.", "customerportal.", "staging"])
        #expect(self.pieces("customer_portal-next/generation")
            == ["customer_", "portal-", "next/", "generation"])
        #expect(self.pieces("CustomerPortalNextGeneration") == ["Customer", "Portal", "Next", "Generation"])
    }

    @Test
    func `a version stays in one piece`() {
        #expect(self.pieces("customerportal-release-27.1.2") == ["customerportal-", "release-", "27.1.2"])
    }

    @Test(arguments: ["iPhone 16 Pro", "GitHub", "iOS 18.5 (22F77)", "node_modules folders", ""])
    func `short words are left alone`(name: String) {
        #expect(BreakableName(name).text == name)
    }

    @Test
    func `a count is never alone on a line`() {
        #expect(BreakableName("Shared package checkouts (1)").text == "Shared package checkouts\u{A0}(1)")
    }

    @Test
    func `only the breaks are added`() {
        let name = "a  Folder-name_with.everything/InOneLongWord and more"
        #expect(BreakableName(name).text.replacing("\u{200B}", with: "") == name)
    }

    @MainActor
    @Test
    func `text goes on to the next line there`() {
        let size = { (text: String, width: CGFloat) in
            NSHostingController(rootView: Text(text)).sizeThatFits(in: CGSize(width: width, height: 1000))
        }
        let first = size("customerportal_", 1000)
        // Room for two letters more, which stay with their part.
        let name = size(BreakableName("customerportal_nextgeneration").text, first.width + 18)
        #expect(name.height > first.height * 1.5)
        #expect(abs(name.width - max(first.width, size("nextgeneration", 1000).width)) <= 1)
    }
}
