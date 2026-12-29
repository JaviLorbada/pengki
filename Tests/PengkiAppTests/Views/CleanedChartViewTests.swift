import AppKit
import PengkiKit
import SwiftUI
import Testing
@testable import PengkiApp

/// The Cleaned screen's chart by pointer, by keyboard and for VoiceOver, which
/// can't see its bars.
@MainActor
@Suite("Cleaned chart")
struct CleanedChartViewTests {
    private let model: CleanedViewModel
    private let summary: CleanedSummary

    init() throws {
        let record = try CleanedRecord()
        let reading = FakeCleanedReading()
        reading.history = try CleanedHistory(lines: [
            record.clean(record.ago(2), 2000, of: .npmCache),
            record.clean(record.ago(2), 5000, of: .derivedData),
            record.clean(record.ago(0), 4000, of: .homebrew),
        ])
        let scan = FakeScanResults()
        scan.statusFacts.now = record.now
        self.model = CleanedViewModel(record: reading, scan: scan, calendar: record.calendar)
        self.summary = try #require(self.model.summary)
    }

    private func window() -> KeyboardWindow {
        KeyboardWindow(CleanedChartView(summary: self.summary).environment(self.model), width: 700, height: 300)
    }

    @Test
    func `VoiceOver reads each bar in one go: its dates, its total and its caches`() throws {
        #expect(AssistiveClient().isListening)
        let keyboard = self.window()
        defer { keyboard.close() }
        let chart = try #require(keyboard.tree.all.first { $0.label.hasPrefix("Cleaned, ") })
        #expect(chart.role == "AXGroup")
        #expect(chart.label == "Cleaned, Since Sunday, when Pengki started counting, day by day")
        #expect(chart.children.map(\.label) == [
            "Wednesday 23 December, before Pengki started counting, Unknown",
            "Thursday 24 December, before Pengki started counting, Unknown",
            "Friday 25 December, before Pengki started counting, Unknown",
            "Saturday 26 December, before Pengki started counting, Unknown",
            "Sunday 27 December, 7.2 GB, Xcode 5.1 GB, npm 2.0 GB",
            "Monday 28 December, Nothing",
            "Today, 4.1 GB, Homebrew 4.1 GB",
        ])
        #expect(keyboard.tree.all.count { $0.label.contains("GB") } == 2, "and none of what is drawn a second time")
    }

    @Test
    func `the chart is one Tab stop that starts at today's bar, and Left and Right walk the bars`() async {
        let keyboard = await self.unfocusedWindow()
        defer { keyboard.close() }
        keyboard.tab()
        await Condition { self.model.pointed == 6 }.met()
        for (key, bar) in [(KeyboardWindow.Key.left, 5), (.left, 4), (.right, 5)] {
            keyboard.press(key)
            await Condition { self.model.pointed == bar }.met()
        }
    }

    @Test
    func `the pointer is at the bar nearest to it until it leaves, and the arrow keys go on from there`() async {
        let keyboard = await self.unfocusedWindow()
        defer { keyboard.close() }
        self.pointer(.mouseEntered, at: 222, in: keyboard.window)
        await Condition { self.model.pointed == 2 }.met()
        for (x, bar) in [(CGFloat(326), 3), (600, 6)] {
            self.pointer(.mouseMoved, at: x, in: keyboard.window)
            await Condition { self.model.pointed == bar }.met()
        }
        self.pointer(.mouseExited, at: 600, in: keyboard.window)
        await Condition { self.model.pointed == nil }.met()

        self.pointer(.mouseEntered, at: 222, in: keyboard.window)
        await Condition { self.model.pointed == 2 }.met()
        keyboard.tab()
        keyboard.press(.right)
        await Condition { self.model.pointed == 3 }.met()
        self.pointer(.mouseExited, at: 222, in: keyboard.window)
        await Condition { self.model.pointed == nil }.met()
    }

    /// Opening the window gives the chart the focus, which a test of it takes away.
    private func unfocusedWindow() async -> KeyboardWindow {
        let keyboard = self.window()
        await Condition { self.model.pointed == 6 }.met()
        keyboard.window.makeFirstResponder(nil)
        await Condition { self.model.pointed == nil }.met()
        return keyboard
    }

    /// What AppKit tells a window's view of the pointer, which stays where it is.
    private func pointer(_ type: NSEvent.EventType, at x: CGFloat, in window: NSWindow) {
        let location = NSPoint(x: x, y: 150)
        let now = ProcessInfo.processInfo.systemUptime
        for area in window.contentView?.trackingAreas ?? [] {
            let view = area.owner as? NSResponder
            if type == .mouseMoved {
                NSEvent.mouseEvent(
                    with: type,
                    location: location,
                    modifierFlags: [],
                    timestamp: now,
                    windowNumber: window.windowNumber,
                    context: nil,
                    eventNumber: 0,
                    clickCount: 0,
                    pressure: 0,
                )
                .map { view?.mouseMoved(with: $0) }
            } else {
                unsafe NSEvent.enterExitEvent(
                    with: type,
                    location: location,
                    modifierFlags: [],
                    timestamp: now,
                    windowNumber: window.windowNumber,
                    context: nil,
                    eventNumber: 0,
                    // SwiftUI asks the event for its area, which this is the number of.
                    trackingNumber: Int(bitPattern: ObjectIdentifier(area)),
                    userData: nil,
                )
                .map { type == .mouseEntered ? view?.mouseEntered(with: $0) : view?.mouseExited(with: $0) }
            }
        }
    }
}
