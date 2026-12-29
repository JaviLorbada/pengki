import AppKit
import PengkiKit
import SwiftUI
import Testing
@testable import PengkiApp

/// The Cleaned screen's numbers and header, as VoiceOver reads them and where
/// they are.
@MainActor
@Suite("Cleaned screen's views")
struct CleanedViewTests {
    private let model: CleanedViewModel

    init() throws {
        let record = try CleanedRecord()
        let reading = FakeCleanedReading()
        // Its number isn't sure, which takes the most lines to say.
        reading.history = try CleanedHistory(
            lines: [
                record.clean(record.ago(60), 3000, of: .derivedData, atLeast: true),
                record.clean(record.ago(1), 2000, of: .npmCache),
                record.clean(record.ago(0), 4000, of: .homebrew),
            ],
            broken: 1,
        )
        let scan = FakeScanResults()
        scan.statusFacts.now = record.now
        self.model = CleanedViewModel(record: reading, scan: scan, calendar: record.calendar)
        self.model.period = .quarter
    }

    private func tree(width: CGFloat) -> AccessibilityTree {
        AccessibilityTree(CleanedContentView().environment(self.model), width: width, height: 700)
    }

    private func frame(ofChartIn tree: AccessibilityTree) throws -> CGRect {
        let chart = try #require(tree.all.first { $0.label.hasPrefix("Cleaned, ") }).frame
        return chart.offsetBy(dx: -tree.root.frame.minX, dy: -tree.root.frame.minY)
    }

    @Test(arguments: [WindowLayout.centerMinimumWidth, 700])
    func `a bar pointed at says its own numbers around a chart that stays where it is`(width: CGFloat) throws {
        #expect(AssistiveClient().isListening)
        let whole = self.tree(width: width)
        let caches = ["Xcode, At least 3.1 GB", "Homebrew, 4.1 GB", "npm, 2.0 GB"]
        #expect(whole.all.map(\.label).filter(caches.contains) == caches)
        #expect(whole.all.contains { $0.label.contains("About 9.2 GB") || $0.value.contains("About 9.2 GB") })

        self.model.point(at: 12)
        let last = self.tree(width: width)
        let pointed = ["Xcode, nothing", "Homebrew, 4.1 GB", "npm, 2.0 GB"]
        #expect(last.all.map(\.label).filter(pointed.contains) == pointed)
        #expect(last.all.contains { $0.label.contains("About 6.1 GB") || $0.value.contains("About 6.1 GB") })
        #expect(try self.frame(ofChartIn: last) == self.frame(ofChartIn: whole))
    }

    @Test
    func `the header has the period to pick, and neither the scan's controls nor the inspector's`() throws {
        #expect(AssistiveClient().isListening)
        let app = FakeApp().app()
        let header = CenterHeaderView(title: "", subtitle: "").environment(models: app)
        let scan = ["Ring", "Blocks", "Scan Again"]
        let periods = ["7 days", "30 days", "90 days"]
        let overview = AccessibilityTree(header, width: 700, height: 80).all.map(\.label)
        #expect(scan.allSatisfy(overview.contains) && !periods.contains(where: overview.contains))

        app.window.show(.cleaned)
        let cleaned = AccessibilityTree(header, width: WindowLayout.centerMinimumWidth, height: 80).all
        let labels = cleaned.map(\.label)
        #expect(periods.allSatisfy(labels.contains) && !scan.contains(where: labels.contains))
        #expect(!labels.contains { $0.contains("Inspector") })
        try #require(cleaned.first { $0.label == "90 days" }).press()
        #expect(app.cleaned.period == .quarter)
    }

    @Test
    func `every status is whole beside the period at the center's narrowest`() throws {
        #expect(AssistiveClient().isListening)
        let record = try CleanedRecord()
        let reading = FakeCleanedReading()
        let scan = FakeScanResults()
        scan.statusFacts.now = record.now
        let model = CleanedViewModel(record: reading, scan: scan, calendar: record.calendar)
        let app = FakeApp().app()
        app.window.show(.cleaned)
        for lines in try [[], [record.clean(record.ago(1), 9)], [record.clean(record.ago(1), 9, to: .forGood)]] {
            reading.history = CleanedHistory(lines: lines)
            let status = model.subtitle
            let header = CenterHeaderView(title: "Cleaned", subtitle: status).environment(models: app)
            let width = WindowLayout.centerMinimumWidth
            let tree = AccessibilityTree(header, width: width, height: CenterHeaderView.height).all
            let words = try #require(tree.first { status == $0.label || status == $0.value }).frame
            let period = try #require(tree.first { $0.label == "Period" }).frame
            let font = NSFont.preferredFont(forTextStyle: .callout)
            let whole = NSAttributedString(string: status, attributes: [.font: font]).size().width
            #expect(whole > 0 && words.width >= whole - 1, "\(status)")
            #expect(period.minX - words.maxX >= CenterHeaderView.textGap - 0.5, "\(status)")
            #expect(period.height == CenterHeaderView.controlHeight)
        }
    }
}
