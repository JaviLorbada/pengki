import Foundation
import Testing
@testable import PengkiApp

@Suite("How long ago, in the list of every screen's biggest things")
struct TimeAgoTests {
    /// 2026-10-14, 15:06 in UTC.
    private let ago = TimeAgo(now: Date(timeIntervalSince1970: 1_792_000_000))

    @Test(arguments: [
        ("2026-10-15", "today"),
        ("2026-10-14", "today"),
        ("2026-10-13", "yesterday"),
        ("2026-10-11", "3 days ago"),
        ("2026-07-08", "3 months ago"),
        ("some day", "some day"),
    ])
    func `a day says how long ago it was`(day: String, words: String) {
        #expect(self.ago.text(day: day) == words)
    }

    @Test
    func `a date still to come is now`() {
        #expect(self.ago.text(self.ago.now + 9000) == "just now")
        #expect(self.ago.text(self.ago.now - 50 * 3600) == "2 days ago")
    }
}
