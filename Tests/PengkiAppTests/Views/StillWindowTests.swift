import SwiftUI
import Testing
@testable import PengkiApp

/// The window's charts behind the menu bar panel, which cleans.
@MainActor
@Suite("Still window")
struct StillWindowTests {
    private let fake = FakeApp()

    private func drawn(_ chart: some View, of app: AppCoordinator) -> DrawnView {
        DrawnView(
            chart.modifier(StillWindow())
                .environment(models: app)
                .environment(\.appearsActive, true)
                .background(.white),
            width: 700,
            height: 300,
        )
    }

    private func charts(of app: AppCoordinator) -> [DrawnView] {
        let contrast = ChartContrast(.standard)
        return [
            self.drawn(RingChartView(contrast: contrast), of: app),
            self.drawn(BlocksChartView(contrast: contrast), of: app),
        ]
    }

    @Test
    func `its ring and its blocks keep no piece of what the panel cleaned, then or later`() async throws {
        self.fake.writeFourItems()
        let app = await self.fake.scannedApp()
        let charts = self.charts(of: app)
        charts.forEach { _ = $0.picture() }

        await app.menuBar.clean()
        for wait in [0, 1200] {
            try await Task.sleep(for: .milliseconds(wait))
            for (chart, fresh) in zip(charts, self.charts(of: app)) {
                #expect(chart.picture() == fresh.picture())
            }
        }
    }
}
