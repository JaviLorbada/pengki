import PengkiKit
import SwiftUI
import Testing
@testable import PengkiApp

/// The Simulator runtimes screen in the whole window: why a runtime is
/// flagged is never cut.
@MainActor
@Suite("Simulator runtimes' flags")
struct RuntimeFlagsTests {
    private let flag = "8888 days unused, no simulators"

    /// Two runtimes with the longest flag there is, a short name and a long one.
    private let runtimes = [("iOS", "18.5", "22F77"), ("visionOS", "26.4.1", "23O5209m")].map { runtime in
        SimulatorRuntime(
            id: runtime.0,
            identifier: runtime.0,
            platform: runtime.0,
            version: runtime.1,
            build: runtime.2,
            kilobytes: 127_441_407,
            lastUsedDay: "2002-08-30",
            daysSinceUsed: 8888,
            simulatorCount: 0,
        )
    }

    /// The window at its narrowest, at 720 points and on both sides of where
    /// the inspector docks, with either runtime selected.
    @Test(arguments: [WindowLayout.minimumWidth, 720, 960, 1280], ["iOS", "visionOS"])
    func `every flag is whole, selected or not`(window: CGFloat, selected: String) throws {
        let app = FakeApp().app(extras: Extras(runtimes: self.runtimes))
        app.window.show(.simulatorRuntimes)
        try app.runtimes.select(#require(self.runtimes.first { $0.id == selected }))
        let tree = AccessibilityTree(ContentView().environment(models: app), width: window, height: 700)
        let list = try #require(tree.all.first { $0.label == "Runtimes" && !$0.children.isEmpty })
        let flags = list.all.filter { $0.children.isEmpty && $0.label + $0.value == self.flag }
        #expect(flags.count == self.runtimes.count)
        let whole = NSHostingController(rootView: BadgeView(text: self.flag, status: .flagged))
            .sizeThatFits(in: CGSize(width: 1000, height: 100))
        for flag in flags {
            #expect(abs(flag.frame.width - whole.width) <= 1, "\(flag.frame.width) of \(whole.width) points")
            #expect(list.frame.contains(flag.frame))
        }
    }
}
