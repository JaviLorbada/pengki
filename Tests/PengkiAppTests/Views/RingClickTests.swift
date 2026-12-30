import AppKit
import PengkiKit
import SwiftUI
import Testing
@testable import PengkiApp

/// The two rings, drawn from the real models on a fake home, under the mouse.
@MainActor
@Suite("Clicks on the ring")
struct RingClickTests {
    private let fake = FakeApp()
    /// The ring is at the left of the view, 240 points across.
    private let center = CGPoint(x: 120, y: 150)

    /// The middle of the outer and of the inner ring, from the center.
    private enum Ring: CGFloat {
        case outer = 105
        case inner = 75
    }

    @Test
    func `the pointer passing over the ring isn't followed`() async {
        let window = await self.window(of: self.scannedApp())
        #expect(window.followedAreas.isEmpty)
        window.close()
    }

    /// The caches found are npm's and the other tools', as big as each other:
    /// each has a half, npm's the right one.
    @Test
    func `a click on the outer ring opens the item's cache, also where the inner ring's chart has a corner`() async {
        let app = await self.scannedApp()
        let window = self.window(of: app)
        for (degrees, item) in [(90.0, Item.npmCache), (270, .toolCaches), (45, .npmCache), (225, .toolCaches)] {
            app.window.show(item == .npmCache ? .cache(.xcode) : .cache(.npm))
            window.click(self.point(.outer, degrees))
            await Condition { app.overview.selection == item }.met()
            #expect(app.window.screen == .cache(item.family), "at \(degrees) degrees")
        }
        window.close()
    }

    @Test
    func `a click on the inner ring opens the cache, and another goes back to them all`() async {
        let app = await self.scannedApp()
        let window = self.window(of: app)
        for screen in [Screen.cache(.npm), .overview, .cache(.npm)] {
            window.click(self.point(.inner, 90))
            await Condition { app.window.screen == screen }.met()
        }
        window.close()
    }

    private func scannedApp() async -> AppCoordinator {
        self.fake.write(64, to: ".npm/_cacache")
        self.fake.write(64, to: "Library/Caches/CocoaPods")
        return await self.fake.scannedApp()
    }

    private func window(of app: AppCoordinator) -> MouseWindow {
        MouseWindow(
            RingChartView(contrast: ChartContrast(.standard)).environment(models: app),
            width: 700,
            height: 300,
        )
    }

    /// The point on `ring` that many degrees clockwise from its top.
    private func point(_ ring: Ring, _ degrees: Double) -> CGPoint {
        let angle = Angle(degrees: degrees).radians
        return CGPoint(
            x: self.center.x + ring.rawValue * sin(angle),
            y: self.center.y - ring.rawValue * cos(angle),
        )
    }
}
