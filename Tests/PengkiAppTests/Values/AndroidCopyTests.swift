import Foundation
import PengkiKit
import Testing
@testable import PengkiApp

@Suite("Android copy")
struct AndroidCopyTests {
    private let now = Date(timeIntervalSince1970: 1_793_000_000)

    private func badge(_ kind: AndroidEntry.Kind, daysAgo: Double?) -> String? {
        AndroidEntry(
            kind: kind,
            path: "/sdk/part",
            title: "Pixel 9",
            kilobytes: 8192,
            lastUsed: daysAgo.map { self.now.addingTimeInterval(-$0 * 24 * 3600) },
        ).badge(staleDays: 90, now: self.now)
    }

    @Test
    func `a flagged emulator's or system image's badge says for how long it has gone unused`() {
        #expect(self.badge(.emulator, daysAgo: 144) == "144 days unused")
        #expect(self.badge(.systemImage, daysAgo: 90) == "90 days unused")
    }

    @Test
    func `the others have none`() {
        #expect(self.badge(.emulator, daysAgo: 89) == nil)
        #expect(self.badge(.emulator, daysAgo: nil) == nil)
        #expect(self.badge(.studio, daysAgo: 400) == nil, "an install is never flagged")
    }
}
