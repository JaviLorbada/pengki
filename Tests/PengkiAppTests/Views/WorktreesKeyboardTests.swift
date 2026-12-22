import AppKit
import PengkiKit
import SwiftUI
import Testing
@testable import PengkiApp

/// The worktrees by keyboard, with Keyboard navigation off, as a Mac comes:
/// the list is one Tab stop, and the arrows move the selection in it.
@MainActor
@Suite(
    "Worktrees keyboard",
    .enabled("Keyboard navigation is off, as a Mac comes") {
        await MainActor.run { !NSApplication.shared.isFullKeyboardAccessEnabled }
    },
)
struct WorktreesKeyboardTests {
    @Test
    func `Down and Up move the selection through the worktrees, stopping at either end`() async {
        let fake = FakeApp()
        let app = fake.app(extras: sampleExtras)
        app.window.show(.worktrees)
        let keyboard = KeyboardWindow(WorktreesView().environment(models: app), height: 600)
        defer { keyboard.close() }

        keyboard.tab()
        // From the first with nothing to lose, shown before any is chosen.
        keyboard.press(.down)
        await Condition { app.worktrees.current == sampleWorktrees[2] }.met()
        #expect(app.worktrees.current == sampleWorktrees[2])
        for _ in 0..<5 {
            keyboard.press(.up)
        }
        keyboard.press(.down)
        await Condition { app.worktrees.current == sampleWorktrees[1] }.met()
        #expect(app.worktrees.current == sampleWorktrees[1])
    }

    @Test
    func `VoiceOver finds one focused group holding each worktree's row, and the arrows move its selection`(
    ) async throws {
        #expect(AssistiveClient().isListening)
        let fake = FakeApp()
        let app = fake.app(extras: sampleExtras)
        app.window.show(.worktrees)
        let keyboard = KeyboardWindow(WorktreesView().environment(models: app), height: 600)
        defer { keyboard.close() }

        keyboard.tab()
        let list = try #require(keyboard.tree.all.first { $0.role == "AXGroup" && $0.label == "Worktrees" })
        #expect(list.isFocused)
        #expect(list.children.count == sampleWorktrees.count)
        for (row, worktree) in zip(list.children, sampleWorktrees) {
            #expect(row.label.hasPrefix("\(worktree.name), "))
            #expect(!row.isFocused)
        }
        #expect(list.children.filter(\.isSelected).map(\.label) == [list.children[1].label])

        keyboard.press(.down)
        await Condition { app.worktrees.current == sampleWorktrees[2] }.met()
        let moved = try #require(keyboard.tree.all.first { $0.role == "AXGroup" && $0.label == "Worktrees" })
        #expect(moved.children.filter(\.isSelected).map(\.label) == [moved.children[2].label])
        // Its own button is still there, for VoiceOver to press.
        #expect(moved.children[2].all.contains { $0.role == "AXButton" && $0.label == "Remove Worktree" })
    }

    @Test
    func `the worktree the arrows reach scrolls into view`() async throws {
        let fake = FakeApp()
        var extras = sampleExtras
        extras.worktrees = (1...30).map { GitWorktree(named: "worktree-\($0)") }
        let app = fake.app(extras: extras)
        app.window.show(.worktrees)
        let keyboard = KeyboardWindow(WorktreesView().environment(models: app), height: 400)
        defer { keyboard.close() }
        let scrollView = try #require(keyboard.window.contentView.flatMap(self.scrollView(in:)))
        let top = scrollView.documentVisibleRect.minY

        keyboard.tab()
        for _ in 0..<30 {
            keyboard.press(.down)
        }
        let last = try #require(extras.worktrees.last)
        await Condition { app.worktrees.current == last }.met()
        // Scrolling isn't observable: look again for a moment.
        for _ in 0..<50 where scrollView.documentVisibleRect.minY == top {
            try await Task.sleep(for: .milliseconds(20))
        }
        #expect(scrollView.documentVisibleRect.minY > top)
    }

    private func scrollView(in view: NSView) -> NSScrollView? {
        (view as? NSScrollView) ?? view.subviews.lazy.compactMap { self.scrollView(in: $0) }.first
    }
}
