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

    @Test(arguments: [
        (AndroidEntry.Kind.emulator, "used 3 months ago"), (.systemImage, "used 3 months ago"),
        (.studio, "opened 3 months ago"),
    ])
    func `a row says how long ago it was last used, and the inspector the day`(kind: AndroidEntry.Kind, words: String) {
        let used = self.now.addingTimeInterval(-98 * 24 * 3600)
        let entry = AndroidEntry(kind: kind, path: "/a", title: "A", kilobytes: 1, lastUsed: used)
        #expect(AndroidWords.lastUse(entry, now: self.now) == words)
        #expect(AndroidWords.usage(entry, staleDays: 90)?.contains(" on \(DayFormat.utc(used)), ") == true)
    }

    @Test
    func `the others have none`() {
        #expect(self.badge(.emulator, daysAgo: 89) == nil)
        #expect(self.badge(.emulator, daysAgo: nil) == nil)
        #expect(self.badge(.studio, daysAgo: 400) == nil, "an install is never flagged")
    }
}
