import PengkiKit
import SwiftUI
import Testing
@testable import PengkiApp

/// How the ring's total moves while a clean runs: in place as a delete
/// counts an item down, rolling as the item ends.
@MainActor
@Suite("Ring total view")
struct RingTotalViewTests {
    private let scan = FakeScanResults()

    init() {
        self.scan.tally = Self.tally(.cleaning)
    }

    /// DerivedData going, or gone, beside 500 MB of Homebrew.
    private static func tally(_ state: ScanRow.State) -> Tally {
        Tally(ordered: [
            ScanRow(.homebrew, .measured, kilobytes: 500_000),
            ScanRow(.derivedData, state, kilobytes: 300_000),
        ])
    }

    /// The total as it is on screen in a window that is never shown.
    private func total(of scan: FakeScanResults) -> DrawnView {
        let overview = OverviewViewModel(
            window: FakeNavigation(.overview),
            scan: scan,
            cleaning: FakeCleaning(),
            totals: FakeCleaningTotals(),
            apps: FakeRunningApps(),
            preferences: Preferences(storage: InMemoryPreferencesStore()),
            finder: RecordingFileRevealer(),
            pasteboard: RecordingPasteboard(),
        )
        return DrawnView(RingTotalView(fontSize: 30).environment(overview), width: 200, height: 60)
    }

    /// The total at rest, as the scan has it now.
    private func atRest() -> Data {
        let still = FakeScanResults()
        still.tally = self.scan.tally
        still.removed = self.scan.removed
        return self.total(of: still).picture()
    }

    @Test
    func `the total counts down in place while a clean deletes an item`() {
        let total = self.total(of: self.scan)
        let before = total.picture()
        self.scan.removed = [.derivedData: 120_000 * 1024]
        let after = total.picture()
        #expect(after != before)
        #expect(after == self.atRest(), "rolling digits are drawn on the CPU, every frame")
    }

    @Test(.enabled("Reduce Motion is off: with it on, nothing rolls") {
        await MainActor.run { !Motion.reduced }
    })
    func `the total rolls once the item is gone`() {
        let total = self.total(of: self.scan)
        self.scan.removed = [.derivedData: 120_000 * 1024]
        _ = total.picture()
        self.scan.removed = [:]
        self.scan.tally = Self.tally(.cleaned)
        #expect(total.picture() != self.atRest(), "still on its way there")
    }

    /// `ScanModel` ends an item inside an animation of its own, at the pace
    /// the digits must not take.
    @Test(
        .enabled("Reduce Motion is off: with it on, nothing rolls") {
            await MainActor.run { !Motion.reduced }
        },
        arguments: [ScanRow.State.cleaned, .measured],
    )
    func `the roll is over in well under a second, whether the item went or a delete failed`(
        end: ScanRow.State,
    ) async throws {
        let total = self.total(of: self.scan)
        self.scan.removed = [.derivedData: 120_000 * 1024]
        _ = total.picture()
        withAnimation(.easeInOut(duration: 0.4)) {
            self.scan.removed = [:]
            self.scan.tally = Self.tally(end)
        }
        #expect(total.picture() != self.atRest(), "still on its way there")
        try await Task.sleep(for: .milliseconds(700))
        #expect(total.picture() == self.atRest(), "at its usual pace a roll takes 0.95 s")
    }
}
