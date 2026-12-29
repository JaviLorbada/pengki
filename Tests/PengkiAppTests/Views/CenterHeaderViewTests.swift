import AppKit
import PengkiKit
import SwiftUI
import Testing
@testable import PengkiApp

/// The header as drawn, measured: where its words end and its controls start.
@MainActor
@Suite("Center header")
struct CenterHeaderViewTests {
    /// The header's width in a window 720 points wide, where the words come
    /// and where the bar does, and in windows 960 and 1280 wide.
    nonisolated static let widths: [CGFloat] = [WindowLayout.centerMinimumWidth, 569, 570, 639, 640, 688, 704, 1016]
    private static let longest = "Scanned 59 minutes ago, 16 items. Xcode and Simulator are closed. "
        + "1.2 GB moved to Trash this session. 3.4 GB deleted this session. Built from 506cc8c."

    /// The header's elements, from its own top-leading corner. Its toggle is
    /// there, as while the inspector floats.
    private func header(
        _ app: AppCoordinator,
        _ status: String,
        width: CGFloat,
        sidebarHidden: Bool,
    ) -> (texts: [AccessibilityElement], controls: [AccessibilityElement], corner: CGPoint) {
        app.window.detailWidthChanged(WindowLayout.inspectorHideBelow - 1)
        let view = CenterHeaderView(title: "Simulator runtimes", subtitle: status, sidebarHidden: sidebarHidden)
        let tree = AccessibilityTree(view.environment(models: app), width: width, height: CenterHeaderView.height)
        let texts = tree.all.filter { $0.role == "AXStaticText" }
        let controls = tree.all.filter { !($0.label + $0.title).isEmpty && $0.role != "AXStaticText" }
        let frame = tree.root.frame
        return (texts, controls, CGPoint(x: frame.minX, y: frame.maxY))
    }

    /// What a text says, which AppKit gives as its value or its label.
    private func words(_ text: AccessibilityElement) -> String {
        text.value.isEmpty ? text.label : text.value
    }

    private func width(of text: String) -> CGFloat {
        NSAttributedString(string: text, attributes: [.font: NSFont.preferredFont(forTextStyle: .callout)]).size().width
    }

    @Test(arguments: widths, [false, true])
    func `no words come within 24 points of a control, at any width`(width: CGFloat, sidebarHidden: Bool) throws {
        let fake = FakeApp()
        let app = fake.app(extras: sampleExtras)
        for screen in [Screen.overview, .worktrees, .biggestThings, .simulatorRuntimes] {
            app.window.screen = screen
            for status in [Self.longest, String(repeating: "one long sentence ", count: 20)] {
                let header = self.header(app, status, width: width, sidebarHidden: sidebarHidden)
                #expect(header.texts.map(self.words) == ["Simulator runtimes", status], "every sentence is said")
                let first = try #require(header.controls.map(\.frame.minX).min())
                let last = try #require(header.texts.map(\.frame.maxX).max())
                #expect(first - last >= CenterHeaderView.textGap - 0.5, "\(screen) at \(width)")
            }
        }
    }

    @Test(arguments: widths, [false, true])
    func `the first sentence is whole beside every control, scanning or not`(
        width: CGFloat,
        sidebarHidden: Bool,
    ) throws {
        // With the sidebar hidden the window has no less than this.
        guard !sidebarHidden || width >= WindowLayout.minimumWidth - 2 * WindowLayout.gap else {
            return
        }

        let fake = FakeApp()
        let app = fake.app(extras: sampleExtras)
        for first in ["Scanned 59 minutes ago, 16 items.", "Scanning, 12 of 16 items measured."] {
            if first.hasPrefix("Scanning") {
                app.scan.scan()
                #expect(app.scan.isScanning)
            }
            let header = self.header(app, "\(first) Built from 506cc8c.", width: width, sidebarHidden: sidebarHidden)
            let status = try #require(header.texts.last)
            #expect(status.frame.width >= self.width(of: first) - 1, "\(first) at \(width)")
        }
        app.scan.stopScan()
    }

    @Test(arguments: widths, [false, true])
    func `a project with a long name leaves the worktrees' status as much room`(
        width: CGFloat,
        sidebarHidden: Bool,
    ) throws {
        guard !sidebarHidden || width >= WindowLayout.minimumWidth - 2 * WindowLayout.gap else {
            return
        }

        let name = "a-project-with-a-very-long-name"
        let long = GitWorktree(named: "fix", repository: "/Users/someone/Code/\(name)")
        let fake = FakeApp()
        let app = fake.app(extras: sampleExtras.replacing(worktrees: sampleWorktrees + [long]))
        app.window.screen = .worktrees
        app.worktrees.project = long.repository
        app.scan.scan()
        let first = "Scanning, 12 of 16 items measured."
        let header = self.header(app, "\(first) Built from 506cc8c.", width: width, sidebarHidden: sidebarHidden)
        let status = try #require(header.texts.last)
        #expect(status.frame.width >= self.width(of: first) - 1, "at \(width)")
        let menu = try #require(header.controls.first { $0.role == "AXMenuButton" })
        #expect(menu.title == name, "said by its symbol too, at \(width)")
        #expect(menu.frame.height == CenterHeaderView.controlHeight, "at \(width)")
        #expect(menu.frame.minX - status.frame.maxX >= CenterHeaderView.textGap - 0.5, "at \(width)")
        app.scan.stopScan()
    }

    @Test(arguments: [460, 700] as [CGFloat])
    func `the one project shown is named by its menu, or else over its list`(width: CGFloat) throws {
        let fake = FakeApp()
        let pebble = GitWorktree(named: "fix", repository: "/Users/someone/Code/Pebble")
        let app = fake.app(extras: sampleExtras.replacing(worktrees: sampleWorktrees + [pebble]))
        app.window.screen = .worktrees
        app.worktrees.project = pebble.repository
        let menu = try #require(self.header(app, "", width: width, sidebarHidden: false)
            .controls
            .first { $0.role == "AXMenuButton" })
        let screen = WorktreesContentView()
            .environment(models: app)
            .environment(\.cardWidth, WindowLayout.cardWidth(forCenterWidth: width))
        let list = AccessibilityTree(screen, width: width, height: 300)
        let isSymbol = menu.frame.width <= 48
        #expect(isSymbol == (width == 460))
        #expect(list.all.contains { $0.label.hasPrefix("Pebble, 1 worktree, ") } == isSymbol, "at \(width)")
    }

    @Test(arguments: widths)
    func `every control is 28 points tall, on the top row's line`(width: CGFloat) {
        let fake = FakeApp()
        let app = fake.app(extras: sampleExtras)
        let header = self.header(app, Self.longest, width: width, sidebarHidden: false)
        // The picker's segments are inside it.
        let controls = header.controls.filter { !["Ring", "Blocks"].contains($0.label) }
        #expect(controls.map(\.label) == ["Chart", "Scan Again", "Hide Inspector"])
        for control in controls {
            #expect(control.frame.height == CenterHeaderView.controlHeight, "\(control.label) at \(width)")
            #expect(header.corner.y - control.frame.midY == WindowLayout.topRowLine, "\(control.label) at \(width)")
        }
    }

    @Test(arguments: widths)
    func `the status has as much room under it as the title has over it`(width: CGFloat) throws {
        let fake = FakeApp()
        let app = fake.app(extras: sampleExtras)
        for screen in [Screen.overview, .worktrees] {
            app.window.screen = screen
            let header = self.header(app, Self.longest, width: width, sidebarHidden: false)
            let title = try #require(header.texts.first).frame
            let status = try #require(header.texts.last).frame
            let over = header.corner.y - title.maxY
            let under = status.minY - (header.corner.y - CenterHeaderView.height)
            #expect(abs(over - under) <= 1, "\(over) over, \(under) under, at \(width)")
        }
    }

    @Test
    func `with the sidebar hidden the title is on the traffic lights' line, and the header is as tall`() throws {
        let fake = FakeApp()
        let app = fake.app(extras: sampleExtras)
        let header = self.header(app, Self.longest, width: 704, sidebarHidden: true)
        let title = try #require(header.texts.first)
        let status = try #require(header.texts.last)
        // They are centered 26 points under the window's top, and the panel starts a gap in.
        let line = header.corner.y - title.frame.midY
        #expect(abs(line - (26 - WindowLayout.gap)) <= 1)
        #expect(title.frame.minX - header.corner.x
            == CenterHeaderView.horizontalPadding + CenterHeaderView.insetWithoutSidebar)
        // The content under it doesn't jump, and no word is cut at its foot.
        #expect(header.corner.y - status.frame.minY <= CenterHeaderView.height)
    }

    @Test
    func `each screen's first sentence fits beside the controls at the center's narrowest`() {
        // Scan Again and the inspector's toggle, as symbols, 10 points apart.
        let controls: CGFloat = 48 + 10 + 48
        let room = WindowLayout.centerMinimumWidth - 2 * CenterHeaderView.horizontalPadding
            - CenterHeaderView.textGap - controls
        let kept = sampleWorktrees.filter { $0.wouldLose != nil }
        let statuses = [
            StatusText.runtimes(sampleExtras.runtimes, isLoading: false),
            StatusText.xcodes(sampleExtras.xcodes, isLoading: false),
            StatusText.androidStudios(sampleAndroid, isLoading: false),
            StatusText.androidSDK(sampleAndroid, isLoading: false),
            StatusText.gradleCaches(sampleAndroid, isLoading: false),
            StatusText.worktrees(sampleWorktrees, isLoading: false),
            StatusText.worktrees(kept, isLoading: false),
            SimulatorsSubtitle(simulators: sampleSimulators, staleDays: 30, isLoading: false).text,
        ] + [ThingsFilter.everything, .gatheringDust].map { filter in
            let app = FakeApp().app()
            app.biggestThings.filter = filter
            return app.biggestThings.subtitle
        }
        for status in statuses {
            let first = StatusSentences(status).shorter.last ?? ""
            #expect(self.width(of: first) <= room, "\(first)")
        }
    }
}
