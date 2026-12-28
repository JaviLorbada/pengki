import PengkiKit
import SwiftUI
import Testing
@testable import PengkiApp

// The window's columns must be able to hold every screen at their minimum
// sizes. When content asks for more, AppKit's split view either grows past
// the window or collapses a column in the middle of a layout pass, which
// raised "more Update Constraints in Window passes than there are views".

@MainActor
@Suite("Window layout")
struct LayoutTests {
    /// Each listing's screen, and the width it needs.
    nonisolated static let screens: [(screen: Screen, width: @MainActor @Sendable (AppCoordinator) -> CGFloat)] = [
        (.xcodeVersions, { XcodesContentView().minimumSize(in: $0).width }),
        (.simulatorRuntimes, { RuntimesContentView().minimumSize(in: $0).width }),
        (.simulators, { SimulatorsContentView().minimumSize(in: $0).width }),
        (.worktrees, { WorktreesContentView().minimumSize(in: $0).width }),
        (.biggestThings, { app in
            app.biggestThings.filter = .everything
            return BiggestThingsContentView().minimumSize(in: app).width
        }),
        (.androidStudios, { AndroidStudiosContentView().minimumSize(in: $0).width }),
        (.androidSDK, { AndroidSDKContentView().minimumSize(in: $0).width }),
        (.gradleCaches, { GradleCachesContentView().minimumSize(in: $0).width }),
    ]

    @Test(arguments: screens)
    func `each listing's screen fits the narrowest center column`(
        _ listing: (screen: Screen, width: @MainActor @Sendable (AppCoordinator) -> CGFloat),
    ) {
        let fake = FakeApp()
        let width = listing.width(self.app(fake, on: listing.screen))
        #expect(width <= WindowLayout.centerMinimumWidth, "needs \(width) points")
    }

    /// Each screen, and the height its inspector needs, whatever is selected.
    nonisolated static let inspectors: [(screen: Screen, height: @MainActor @Sendable (AppCoordinator) -> CGFloat)] = [
        (.overview, { app in
            app.showResults(sampleResults)
            app.overview.select(.derivedData)
            return ItemInspectorView().minimumSize(in: app).height
        }),
        (.xcodeVersions, { XcodeInspectorView().minimumSize(in: $0).height }),
        (.simulatorRuntimes, { app in
            app.runtimes.select(sampleExtras.runtimes[1])
            return RuntimeInspectorView().minimumSize(in: app).height
        }),
        (.simulators, { app in
            app.simulators.select(sampleSimulators[3])
            return SimulatorInspectorView().minimumSize(in: app).height
        }),
        (.worktrees, { app in
            let heights = sampleWorktrees.map { worktree in
                app.worktrees.select(worktree)
                return WorktreeInspectorView().minimumSize(in: app).height
            }
            return heights.max() ?? .infinity
        }),
        (.biggestThings, { BigThingInspectorView().minimumSize(in: $0).height }),
        (.androidStudios, { AndroidInspectorView().minimumSize(in: $0).height }),
        (.androidSDK, { AndroidInspectorView().minimumSize(in: $0).height }),
        (.gradleCaches, { AndroidInspectorView().minimumSize(in: $0).height }),
    ]

    @Test(arguments: inspectors)
    func `no inspector asks the window for more height`(
        _ inspector: (screen: Screen, height: @MainActor @Sendable (AppCoordinator) -> CGFloat),
    ) {
        let fake = FakeApp()
        let height = inspector.height(self.app(fake, on: inspector.screen))
        #expect(height <= WindowLayout.minimumHeight, "needs \(height) points")
    }

    /// The app on `screen`, with something in every listing.
    private func app(_ fake: FakeApp, on screen: Screen) -> AppCoordinator {
        let app = fake.app()
        app.scan.showListings(extras: sampleExtras, android: sampleAndroid)
        app.window.screen = screen
        return app
    }
}

extension LayoutTests {
    @Test
    func `a simulator row takes only values, with no model in its environment`() {
        let row = SimulatorRowView(
            simulator: sampleSimulators[2],
            largest: Double(sampleSimulators[0].kilobytes),
            staleDays: 90,
            isSelected: true,
        ) {}
        #expect(NSHostingController(rootView: row).sizeThatFits(in: .zero).height == 40)
    }

    @Test
    func `the simulators' cards and inspector read only their view model`() {
        // Were they to read a model missing from their environment, SwiftUI
        // would stop the run as it draws them.
        let preferences = Preferences(storage: InMemoryPreferencesStore())
        let listed = SimulatorsViewModel(
            scan: FakeListings(extras: sampleExtras),
            preferences: preferences,
            apps: FakeRunningApps(),
        )
        let none = SimulatorsViewModel(scan: FakeListings(), preferences: preferences, apps: FakeRunningApps())
        for model in [listed, none] {
            let content = NSHostingController(rootView: SimulatorsContentView().environment(model))
            let inspector = NSHostingController(rootView: SimulatorInspectorView().environment(model))
            #expect(content.sizeThatFits(in: .zero).height > 0)
            #expect(inspector.sizeThatFits(in: CGSize(width: 300, height: 600)).height > 0)
        }
    }
}

extension LayoutTests {
    @Test
    func `the overview fits the narrowest center column`() {
        let fake = FakeApp()
        let app = fake.app(extras: sampleExtras)
        app.showResults(sampleResults)
        for style in WindowViewModel.ChartStyle.allCases {
            app.window.chartStyle = style
            let size = OverviewContentView().minimumSize(in: app)
            #expect(size.width <= WindowLayout.centerMinimumWidth, "\(style.rawValue) needs \(size.width) points")
        }
        let footer = OverviewFooterView().padding(.horizontal, 22).minimumSize(in: app)
        #expect(footer.width <= WindowLayout.centerMinimumWidth, "the footer needs \(footer.width) points")
    }

    @Test
    func `the inspector docks only while the center keeps its minimum, and nothing is ever clipped`() {
        let gap = WindowLayout.gap
        #expect(WindowLayout.detailWidthWithInspector >= gap + WindowLayout.centerMinimumWidth + gap + WindowLayout
            .inspectorWidth + gap)
        #expect(WindowLayout.inspectorHideBelow > WindowLayout.detailWidthWithInspector)
        #expect(WindowLayout.inspectorShowFrom > WindowLayout.inspectorHideBelow)
        #expect(WindowLayout.minimumWidth == WindowLayout.sidebar.min + WindowLayout.dividers + gap + WindowLayout
            .centerMinimumWidth + gap)
        #expect(WindowLayout.minimumWidth < 900, "900 points must still show the sidebar and the center")
        #expect(WindowLayout.sidebar.ideal + WindowLayout.inspectorShowFrom < 1100, "1100 points shows all three")
    }

    @Test
    func `the sidebar gives way to the center as the window narrows, within its own limits`() {
        // The sidebar's inset from the window's edge, then the center in its gaps.
        let rest = WindowLayout.gap + WindowLayout.gap + WindowLayout.centerMinimumWidth + WindowLayout.gap
        // The screenshot's window: 686 points, the sidebar dragged to 298.
        #expect(WindowLayout.sidebarMaximum(forWindowWidth: 686) + rest <= 686)
        #expect(WindowLayout.sidebarMaximum(forWindowWidth: WindowLayout.minimumWidth) >= WindowLayout.sidebar.min)
        #expect(WindowLayout.sidebarMaximum(forWindowWidth: 1280) == WindowLayout.sidebar.max)
        #expect(WindowLayout.sidebarMaximum(forWindowWidth: 300) == WindowLayout.sidebar.min)
    }

    @Test
    func `the sidebar keeps room for its names while the window has it`() {
        #expect(WindowLayout.sidebarMinimum(forWindowWidth: 1280) == WindowLayout.sidebar.ideal)
        #expect(WindowLayout.sidebarMinimum(forWindowWidth: WindowLayout.minimumWidth) < WindowLayout.sidebar.ideal)
        for width in stride(from: WindowLayout.minimumWidth, through: 1280, by: 1) {
            #expect(WindowLayout.sidebarMinimum(forWindowWidth: width)
                <= WindowLayout.sidebarMaximum(forWindowWidth: width))
        }
    }

    @Test
    func `the header's controls have room above them, and the inspector's first line shares their line`() {
        // Centered on the traffic lights' line, 26 points from the window's
        // top, the controls came within 2 to 4 points of the panel's edge.
        #expect(WindowLayout.controlInset >= 14)
        #expect(CenterHeaderView.rowHeight >= ChartStylePickerView.height)
        #expect(WindowLayout.controlInset + CenterHeaderView.rowHeight / 2 == WindowLayout.topRowLine)
        // The eyebrow's line is about 13 points.
        #expect(WindowLayout.inspectorTopPadding + 13 / 2 == WindowLayout.topRowLine)
        // The inset, the row and the status under it fit the header.
        #expect(WindowLayout.controlInset + CenterHeaderView.rowHeight + 16
            <= CenterHeaderView.height(sidebarHidden: false))
    }

    @Test
    func `with the sidebar hidden the title goes under the window's controls, and the controls after them`() {
        // The traffic lights and the sidebar's plain toggle end 124 points in.
        let controlsStart = WindowLayout.gap + CenterHeaderView.horizontalPadding + CenterHeaderView.insetWithoutSidebar
        #expect(controlsStart >= 124 + 12)
        // The title's line starts below the row, which is below the traffic
        // lights, centered 26 points down and 14 tall.
        #expect(WindowLayout.gap + WindowLayout.controlInset + CenterHeaderView.rowHeight >= 26 + 7)
        #expect(CenterHeaderView.height(sidebarHidden: true)
            == CenterHeaderView.height(sidebarHidden: false) + CenterHeaderView.titleLineHeight)
        // The controls drop their words by what the inset takes: in the
        // screenshot's 686-point window, with the center 670 wide, the
        // progress drops its text and Ring and Blocks keep theirs.
        let fit = CenterHeaderView.Fit(width: 670 - CenterHeaderView.insetWithoutSidebar)
        #expect(!fit.capsuleText && fit.pickerText)
    }

    @Test
    func `the ring shrinks with its card, and the table drops its bar first`() {
        #expect(RingChartView.diameter(forWidth: 800) == 240)
        #expect(RingChartView.diameter(forWidth: 376) < 200)
        #expect(RingChartView.diameter(forWidth: 100) == 150)
        #expect(!ItemsCardView.showsBar(forWidth: WindowLayout.centerMinimumWidth))
        #expect(ItemsCardView.showsBar(forWidth: 900))
    }
}
