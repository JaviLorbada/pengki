import SwiftUI
import Testing
@testable import PengkiApp

@Suite("Status colors")
struct StatusColorTests {
    @Test
    func `each meaning has a color of its own`() {
        let colors = StatusColor.allCases.map(\.color)
        #expect(Set(colors).count == colors.count)
    }

    @Test
    func `each meaning takes the color the design notes give it`() {
        #expect(StatusColor.active.color == .accentColor)
        #expect(StatusColor.flagged.color == .orange)
        #expect(StatusColor.done.color == .green)
        #expect(StatusColor.caution.color == .yellow)
    }

    @Test
    func `a row is flagged or has nothing to flag`() {
        #expect(StatusColor(flagged: true) == .flagged)
        #expect(StatusColor(flagged: false) == .neutral)
    }

    @Test
    func `a last use is active in use now, flagged once unused, and nothing to flag otherwise`() {
        #expect(StatusColor(lastUse: .inUse) == .active)
        #expect(StatusColor(lastUse: .unused) == .flagged)
        #expect(StatusColor(lastUse: .recent) == .neutral)
        #expect(StatusColor(lastUse: nil) == .neutral)
    }

    @Test
    func `nothing to flag gets no badge, so a badge always means something`() {
        #expect(StatusColor.allCases.filter(\.hasBadge) == [.active, .flagged, .done, .caution])
    }

    @Test
    func `a flagged badge leads with a flag, so its color is never the only sign, and no other does`() throws {
        #expect(StatusColor.allCases.filter { $0.symbol != nil } == [.flagged])
        let symbol = try #require(StatusColor.flagged.symbol)
        #expect(NSImage(systemSymbolName: symbol, accessibilityDescription: nil) != nil)
    }
}
