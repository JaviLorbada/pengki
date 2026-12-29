import AppKit
import PengkiKit
import SwiftUI
import Testing
@testable import PengkiApp

/// The overview by keyboard, with Keyboard navigation off, as a Mac comes:
/// Tab stops only at what takes focus of its own, the list and the
/// inspector's lines. With it on, every button is a stop too, so these
/// tests are skipped.
@MainActor
@Suite(
    "Overview keyboard",
    .enabled("Keyboard navigation is off, as a Mac comes") {
        await MainActor.run { !NSApplication.shared.isFullKeyboardAccessEnabled }
    },
)
struct OverviewKeyboardTests {
    @Test
    func `Down and Up move the selection through the rows largest first, and Space marks the one selected`(
    ) async throws {
        let fake = FakeApp()
        let app = fake.app()
        app.showResults(sampleResults)
        app.overview.select(nil)
        let ordered = app.scan.tally.ordered.map(\.item)
        let keyboard = KeyboardWindow(OverviewView().environment(models: app))
        defer { keyboard.close() }

        keyboard.tab()
        for item in ordered[0...3] {
            keyboard.press(.down)
            await Condition { app.overview.selection == item }.met()
            // Stops here, rather than wait as long for each row after it.
            try #require(app.overview.selection == item)
        }
        keyboard.press(.up)
        await Condition { app.overview.selection == ordered[2] }.met()
        #expect(app.overview.selection == ordered[2])

        keyboard.press(.space)
        await Condition { !app.marks.marked.isEmpty }.met()
        #expect(app.marks.marked == [ordered[2]])
        keyboard.press(.space)
        await Condition { app.marks.marked.isEmpty }.met()
        #expect(app.marks.marked.isEmpty)
    }

    @Test
    func `VoiceOver finds one focused group holding each item's row, and the arrows move its selection`(
    ) async throws {
        #expect(AssistiveClient().isListening)
        let fake = FakeApp()
        let app = fake.app()
        app.showResults(sampleResults)
        let ordered = app.scan.tally.ordered
        let keyboard = KeyboardWindow(OverviewView().environment(models: app))
        defer { keyboard.close() }

        keyboard.tab()
        let list = try #require(keyboard.tree.all.first { $0.role == "AXGroup" && $0.label == "Items" })
        #expect(list.isFocused)
        let spoken = ordered.map { SpokenRow($0, marked: false, warning: nil) }
        #expect(list.children.map(\.label) == spoken.map(\.label))
        #expect(list.children.allSatisfy { $0.role == "AXButton" && !$0.isFocused })
        #expect(list.children.filter(\.isSelected).map(\.label) == [spoken[0].label])

        keyboard.press(.down)
        await Condition { app.overview.selection == ordered[1].item }.met()
        let moved = try #require(keyboard.tree.all.first { $0.role == "AXGroup" && $0.label == "Items" })
        #expect(moved.children.filter(\.isSelected).map(\.label) == [spoken[1].label])
    }

    @Test
    func `the arrows stop on the first and last rows rather than wrapping round`() async {
        let fake = FakeApp()
        let app = fake.app()
        app.showResults(sampleResults)
        let ordered = app.scan.tally.ordered.map(\.item)
        let keyboard = KeyboardWindow(OverviewContentView().environment(models: app))
        defer { keyboard.close() }

        keyboard.tab()
        // Up on the first row stays there, so Down then lands on the second.
        #expect(app.overview.selection == ordered[0])
        keyboard.press(.up)
        keyboard.press(.down)
        await Condition { app.overview.selection == ordered[1] }.met()
        #expect(app.overview.selection == ordered[1])

        // Down on the last row stays there, so Up then lands on the one before.
        app.overview.select(ordered.last)
        keyboard.press(.down)
        keyboard.press(.up)
        await Condition { app.overview.selection == ordered[ordered.count - 2] }.met()
        #expect(app.overview.selection == ordered[ordered.count - 2])

        // Left and Right leave the selection.
        keyboard.press(.left)
        keyboard.press(.right)
        #expect(app.overview.selection == ordered[ordered.count - 2])
    }

    @Test
    func `Tab stops once at the list, then goes on to the inspector, and Shift-Tab comes back`() async {
        let fake = FakeApp()
        let app = fake.app()
        app.showResults(sampleResults)
        let view = HStack(spacing: 0) {
            OverviewContentView()
            ItemInspectorView().frame(width: 320)
        }
        let keyboard = KeyboardWindow(view.environment(models: app), width: 1300)
        defer { keyboard.close() }

        keyboard.tab()
        keyboard.tab()
        // Space ticks the inspector's first line, not a row.
        keyboard.press(.space)
        await Condition { !app.marks.markedParts(of: .derivedData).isEmpty }.met()
        #expect(app.marks.markedParts(of: .derivedData) == [.folder("/dd/P1")])
        #expect(app.marks.marked.isEmpty)

        keyboard.shiftTab()
        keyboard.press(.down)
        await Condition { app.overview.selection != .derivedData }.met()
        #expect(app.overview.selection == app.scan.tally.ordered[1].item)
    }

    @Test
    func `in the inspector, Tab stops at each line and Space ticks it`() async {
        let fake = FakeApp()
        let app = fake.app()
        app.showResults(sampleResults)
        let keyboard = KeyboardWindow(ItemInspectorView().environment(models: app))
        defer { keyboard.close() }

        keyboard.tab()
        keyboard.press(.space)
        await Condition { !app.marks.markedParts(of: .derivedData).isEmpty }.met()
        // The largest project, then the shared compilation cache.
        #expect(app.marks.markedParts(of: .derivedData) == [.folder("/dd/P1")])

        keyboard.tab()
        keyboard.press(.space)
        await Condition { app.marks.markedParts(of: .derivedData).count == 2 }.met()
        #expect(app.marks.markedParts(of: .derivedData) == [.folder("/dd/P1"), .compilationCache])
    }

    @Test
    func `in the inspector, Space ticks a kept folder's line too`() async {
        let fake = FakeApp()
        let app = fake.app()
        let ferris = "/Users/someone/Developer/ferris/target"
        app.showResults([ItemResult(
            item: .cargoBuilds,
            paths: [ferris],
            kilobytes: 8192,
            location: "",
            kept: [KeptFolder(path: ferris, repository: ferris, kilobytes: 8192)],
        )])
        let keyboard = KeyboardWindow(ItemInspectorView().environment(models: app))
        defer { keyboard.close() }

        keyboard.tab()
        keyboard.press(.space)
        await Condition { !app.marks.markedParts(of: .cargoBuilds).isEmpty }.met()
        #expect(app.marks.markedParts(of: .cargoBuilds) == [.folder(ferris)])
    }
}
