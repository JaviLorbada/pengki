import SwiftUI
import Testing
@testable import PengkiApp

@Suite("How the menu of projects looks")
struct ProjectMenuLookTests {
    private func look(isChosen: Bool, isNamed: Bool = false, appearsActive: Bool = true) -> ProjectMenuLook {
        ProjectMenuLook(isChosen: isChosen, isNamed: isNamed, appearsActive: appearsActive)
    }

    @Test
    func `its symbol looks on while one project is chosen, white on the accent as Clean is`() {
        let chosen = self.look(isChosen: true)
        #expect(chosen.tint == Palette.action)
        #expect(chosen.symbol == .white)
        let all = self.look(isChosen: false)
        #expect(all.tint == nil)
        #expect(all.symbol == .primary)
    }

    @Test
    func `in a window behind others it is on in a selected row's gray`() {
        let behind = self.look(isChosen: true, appearsActive: false)
        #expect(behind.tint == Color(nsColor: .unemphasizedSelectedContentBackgroundColor))
        #expect(behind.symbol == .primary)
        #expect(self.look(isChosen: false, appearsActive: false).tint == nil)
    }

    @Test
    func `with the project's name in it, it says so in words and stays plain`() {
        #expect(self.look(isChosen: true, isNamed: true).tint == nil)
        #expect(self.look(isChosen: true, isNamed: true).symbol == .primary)
    }
}
