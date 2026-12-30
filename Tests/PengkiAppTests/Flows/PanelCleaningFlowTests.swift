import Foundation
import PengkiKit
import Testing
@testable import PengkiApp

/// A clean from the menu bar panel, with the real models on a fake home whose
/// Trash is a folder too.
@MainActor
@Suite("Cleaning from the menu bar panel, end to end")
struct PanelCleaningFlowTests {
    private let fake = FakeApp()

    @Test
    func `the window it opens doesn't scan over the clean`() async {
        self.fake.writeFourItems()
        let app = await self.fake.scannedApp()
        await app.menuBar.clean()
        #expect(app.window.openRequests == 1)
        await app.windowAppeared()
        #expect(!app.scan.isScanning, "a scan would take the rows from the clean")

        await Condition { app.scan.rows[.derivedData]?.canPutBack == true && !app.scan.isCleaning }.met()
        await app.windowAppeared()
        #expect(app.scan.isScanning)
        app.scan.stopScan()
    }
}
