import PengkiKit
import SwiftUI
import Testing
@testable import PengkiApp

/// A row says how long ago in the same words on every screen.
@MainActor
@Suite("How long ago, in the rows of every screen")
struct HowLongAgoTests {
    typealias Row = (words: String, row: @MainActor @Sendable () -> AnyView)

    private let app = FakeApp().app()

    private nonisolated static func ago(_ days: Double) -> Date {
        Date(timeIntervalSinceNow: -days * 24 * 3600)
    }

    private nonisolated static func xcode(opened date: Date?) -> InstalledXcode {
        InstalledXcode(path: "/X.app", version: "27.2", build: "1", kilobytes: 9, lastOpened: date, isSelected: false)
    }

    private nonisolated static func entry(_ kind: AndroidEntry.Kind, used: Date?) -> AndroidEntry {
        AndroidEntry(kind: kind, path: "/a", title: "Pixel", kilobytes: 9, lastUsed: used)
    }

    nonisolated static let rows: [Row] = [
        ("used 4 months ago", {
            AnyView(RuntimeRowView(runtime: SimulatorRuntime(
                id: "ios",
                identifier: "com.apple.CoreSimulator.SimRuntime.iOS-27-1",
                platform: "iOS",
                version: "27.1",
                build: "1",
                kilobytes: 9,
                lastUsedDay: DayFormat.utc(Self.ago(130)),
                daysSinceUsed: 130,
                simulatorCount: 1,
            ), largest: 9))
        }),
        ("used yesterday", {
            AnyView(AndroidRowView(entry: Self.entry(.emulator, used: Self.ago(1.1)), largest: 9))
        }),
        ("opened 3 days ago", {
            AnyView(AndroidRowView(entry: Self.entry(.studio, used: Self.ago(3.1)), largest: 9))
        }),
        ("committed 3 weeks ago", {
            var worktree = GitWorktree(named: "web")
            worktree.lastCommit = Self.ago(22)
            return AnyView(WorktreeRowView(worktree: worktree, isSelected: false))
        }),
        ("opened 22 minutes ago", { AnyView(XcodeRowView(xcode: Self.xcode(opened: Self.ago(0.0155)), largest: 9)) }),
        ("opened 10 months ago", { AnyView(XcodeRowView(xcode: Self.xcode(opened: Self.ago(320)), largest: 9)) }),
        ("last opened unknown", { AnyView(XcodeRowView(xcode: Self.xcode(opened: nil), largest: 9)) }),
    ]

    @Test(arguments: rows)
    func `a row says it whole, and no date`(_ row: Row) throws {
        let view = row.row().environment(models: self.app).environment(\.extrasColumns, ExtrasColumns(width: 900))
        let tree = AccessibilityTree(view, width: 900, height: 200)
        let words = tree.all.map { $0.label.isEmpty ? $0.value : $0.label }
        #expect(words.allSatisfy { !$0.contains(/\d{4}-\d\d/) }, "a date is in \(words)")
        let said = try #require(tree.all.first { ($0.label.isEmpty ? $0.value : $0.label) == row.words }, "\(words)")
        let font: Font = row.words.hasPrefix("committed") ? .caption : .callout
        let whole = NSHostingController(rootView: Text(row.words).font(font).lineLimit(1))
            .sizeThatFits(in: CGSize(width: 900, height: 100))
            .width
        #expect(said.frame.width >= whole - 0.5, "\(said.frame.width) of \(whole) points")
    }
}
