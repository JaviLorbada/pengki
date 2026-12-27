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
        self.drawn(RingTotalView(fontSize: 30), of: scan)
    }

    private func drawn(_ view: some View, of scan: FakeScanResults) -> DrawnView {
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
        return DrawnView(view.environment(overview), width: 200, height: 60)
    }

    /// The total at rest, as the scan has it now.
    private func atRest(_ view: some View = RingTotalView(fontSize: 30)) -> Data {
        let still = FakeScanResults()
        still.tally = self.scan.tally
        still.removed = self.scan.removed
        return self.drawn(view, of: still).picture()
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
    /// the digits must not take. It never suspends, as any other test on the
    /// main actor could then hold up the roll, or run past its end.
    @Test(
        .enabled("Reduce Motion is off: with it on, nothing rolls") {
            await MainActor.run { !Motion.reduced }
        },
        arguments: [ScanRow.State.cleaned, .measured],
    )
    func `the roll is over long before one at its usual pace, whether the item went or a delete failed`(
        end: ScanRow.State,
    ) {
        let total = self.total(of: self.scan)
        let usual = self.drawn(UsualRollView(), of: self.scan)
        self.scan.removed = [.derivedData: 120_000 * 1024]
        _ = total.picture()
        _ = usual.picture()
        withAnimation(.easeInOut(duration: 0.4)) {
            self.scan.removed = [:]
            self.scan.tally = Self.tally(end)
        }
        let starts = [total.picture(), usual.picture()]
        let atRest = self.atRest()
        #expect(!starts.contains(atRest), "both still on their way there")
        #expect(self.atRest(UsualRollView()) == atRest, "the same digits in the end")

        for _ in 0..<500 where total.picture() != atRest {
            _ = usual.picture()
            RunLoop.main.run(until: .now + 0.01)
        }
        #expect(total.picture() == atRest)
        #expect(usual.picture() != atRest, "at its usual pace a roll takes 0.95 s, not 0.43")
    }
}

/// The digits as they roll with whatever animation the change comes in.
private struct UsualRollView: View {
    @Environment(OverviewViewModel.self) private var overview

    var body: some View {
        let kilobytes = self.overview.leftKilobytes
        Text(SizeText.of(kilobytes: kilobytes))
            .font(.system(size: 30, weight: .bold))
            .monospacedDigit()
            .contentTransition(.numericText(value: Double(kilobytes)))
    }
}
