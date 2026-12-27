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
    func `the roll is over before one at the usual pace, whether the item went or a delete failed`(
        end: ScanRow.State,
    ) async throws {
        // A Mac too busy to draw between the two ends can't tell, so it looks again.
        var isFirst: Bool?
        for _ in 1...20 where isFirst == nil {
            isFirst = try await self.endsBeforeUsualRoll(end)
        }
        #expect(isFirst == true, "at its usual pace a roll takes 0.95 s")
    }

    /// Whether the total is at rest while a roll at the usual pace, begun
    /// with it, still moves; nil when both ended while it couldn't look, or
    /// neither ends. A roll moves only as the main actor gets to it, so
    /// how long one takes says how busy the other tests are; which is over
    /// first doesn't.
    private func endsBeforeUsualRoll(_ end: ScanRow.State) async throws -> Bool? {
        let scan = FakeScanResults()
        scan.tally = Self.tally(.cleaning)
        scan.removed = [.derivedData: 120_000 * 1024]
        let total = self.total(of: scan)
        let usual = DrawnView(UsualRollView(scan: scan), width: 200, height: 60)
        _ = total.picture()
        _ = usual.picture()
        var lastLook = ContinuousClock.now
        withAnimation(.easeInOut(duration: 0.4)) {
            scan.removed = [:]
            scan.tally = Self.tally(end)
        }
        // Begins both.
        let started = total.picture()
        let usualStarted = usual.picture()
        let still = FakeScanResults()
        still.tally = scan.tally
        let atRest = self.total(of: still).picture()
        let usualAtRest = DrawnView(UsualRollView(scan: still), width: 200, height: 60).picture()
        try #require(started != atRest, "still on its way there")
        try #require(usualStarted != usualAtRest, "still on its way there")

        let stuck = ContinuousClock.now + .seconds(30)
        while ContinuousClock.now < stuck {
            // The total first: if the usual roll still moves after it, the total was over before.
            let isOver = total.picture() == atRest
            let isUsualOver = usual.picture() == usualAtRest
            if isOver, isUsualOver {
                // The usual one takes half a second more, so a moment ago it would have been seen.
                return ContinuousClock.now - lastLook < .milliseconds(250) ? false : nil
            }
            if isOver || isUsualOver {
                return isOver
            }
            lastLook = .now
            try await Task.sleep(for: .milliseconds(10))
        }
        return nil
    }
}

/// The same digits rolling at the pace SwiftUI gives them.
private struct UsualRollView: View {
    let scan: FakeScanResults

    var body: some View {
        let kilobytes = self.scan.tally.reclaimableKilobytes - self.scan.removed.values.reduce(0, +) / 1024
        Text(SizeText.of(kilobytes: kilobytes))
            .font(.system(size: 30, weight: .bold))
            .monospacedDigit()
            .contentTransition(.numericText(value: Double(kilobytes)))
            .animation(.easeInOut(duration: 0.4), value: kilobytes)
    }
}
