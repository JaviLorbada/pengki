import AppKit
import PengkiKit
import SwiftUI
import Testing
@testable import PengkiApp

/// The real sidebar with the same size in every row: a row is taller than the
/// rest when its name takes two lines, and none is ever cut.
@MainActor
@Suite("Sidebar names")
struct SidebarNamesTests {
    /// "130.5 GB", as wide as sizes come: every digit is as wide.
    private let widest: Int64 = 127_441_407
    /// "99.9 GB".
    private let usual: Int64 = 97_558_594

    private func app(kilobytes: Int64) -> AppCoordinator {
        let app = FakeApp().app()
        app.showResults(Family.allCases.compactMap { family in
            Item.allCases.first { $0.family == family }.map { ItemResult($0, kilobytes: kilobytes) }
        })
        let entries = [AndroidEntry.Kind.studio, .platform, .gradleCache].map { kind in
            AndroidEntry(kind: kind, path: "/a", title: "a", detail: "", kilobytes: kilobytes)
        }
        app.scan.showListings(
            extras: Extras(
                xcodes: [InstalledXcode(
                    path: "/Applications/Xcode.app",
                    version: "27.2",
                    build: "27B48",
                    kilobytes: kilobytes,
                    lastOpened: nil,
                    isSelected: true,
                )],
                runtimes: [SimulatorRuntime(
                    id: "A",
                    identifier: "iOS-27-1",
                    platform: "iOS",
                    version: "27.1",
                    build: "24A94401",
                    kilobytes: kilobytes,
                    lastUsedDay: nil,
                    daysSinceUsed: nil,
                    simulatorCount: 0,
                )],
                worktrees: sampleWorktrees,
                simulators: [Simulator(named: "iPhone 17", kilobytes: kilobytes, daysAgo: 1)],
            ),
            android: AndroidReport(studios: [entries[0]], platforms: [entries[1]], gradleCaches: [entries[2]]),
            agents: ["Claude", "Codex"].map { name in
                AgentTool(name: name, parts: [AgentPart(kind: .history, paths: ["/a"], kilobytes: kilobytes)])
            },
        )
        return app
    }

    /// Each row's height, headers too, in a
    /// sidebar `width` wide.
    private func rowHeights(_ app: AppCoordinator, width: CGFloat) throws -> [CGFloat] {
        let keyboard = KeyboardWindow(SidebarView().environment(models: app), width: width, height: 1000)
        defer { keyboard.close() }

        let outline = try #require(keyboard.window.contentView.flatMap(self.outline))
        return (0..<outline.numberOfRows).map { outline.rect(ofRow: $0).height }
    }

    private func outline(in view: NSView) -> NSOutlineView? {
        view as? NSOutlineView ?? view.subviews.lazy.compactMap(self.outline).first
    }

    /// The rows taller than Overview's, the first, which has one line.
    private func wrapped(_ heights: [CGFloat]) -> Int {
        heights.count { $0 > heights[0] }
    }

    @Test(arguments: [720, 1280])
    func `from a window 720 points wide every name has one line beside a size under 100 GB`(window: CGFloat) throws {
        let app = self.app(kilobytes: self.usual)
        let width = WindowLayout.sidebarMinimum(forWindowWidth: window)
        for screen in [Screen.overview, .simulatorRuntimes, .androidSDK] {
            app.window.show(screen)
            let heights = try self.rowHeights(app, width: width)
            #expect(heights.count == 22)
            #expect(self.wrapped(heights) == 0, "\(screen)")
        }
    }

    @Test
    func `with no room for a line beside the widest size, a long name takes two`() throws {
        // Swift packages, Simulator runtimes, SDK and emulators, Gradle caches.
        let heights = try self.rowHeights(self.app(kilobytes: self.widest), width: WindowLayout.sidebar.min)
        #expect(self.wrapped(heights) == 4)
    }

    /// The widths about where the longest names go from two lines to one.
    @Test(arguments: [WindowLayout.sidebar.min, WindowLayout.sidebar.ideal, 252, 253, 254])
    func `no row grows as it is chosen`(width: CGFloat) throws {
        let app = self.app(kilobytes: self.widest)
        app.window.show(.overview)
        let before = try self.rowHeights(app, width: width)
        app.window.show(.androidSDK)
        #expect(try self.rowHeights(app, width: width) == before)
    }

    @Test
    func `the disk's free space goes under its name when both don't fit on a line`() {
        let meter = NSHostingController(rootView: DiskMeterView().environment(models: FakeApp().app()))
        let wide = meter.sizeThatFits(in: CGSize(width: 300, height: 200)).height
        #expect(meter.sizeThatFits(in: CGSize(width: 140, height: 200)).height > wide + 10)
    }
}
