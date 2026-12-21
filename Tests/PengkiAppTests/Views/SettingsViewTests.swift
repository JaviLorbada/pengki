import SwiftUI
import Testing
@testable import PengkiApp

@MainActor
@Suite("Settings view")
struct SettingsViewTests {
    @Test
    func `General, its updates included, shows whole as Settings opens`() throws {
        let app = FakeApp().app(updater: FakeUpdater())
        let host = NSHostingView(rootView: SettingsView().environment(models: app))
        host.frame = CGRect(x: 0, y: 0, width: SettingsLayout.width, height: SettingsLayout.windowHeight)
        let window = NSWindow(contentRect: host.frame, styleMask: [.titled], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = host
        host.layoutSubtreeIfNeeded()

        let form = try #require(self.scrollView(in: host)?.documentView)
        #expect(form.frame.height > 500, "laid out")
        #expect(form.frame.height <= SettingsLayout.idealHeight)
    }

    private func scrollView(in view: NSView) -> NSScrollView? {
        view as? NSScrollView ?? view.subviews.lazy.compactMap(self.scrollView).first
    }
}
