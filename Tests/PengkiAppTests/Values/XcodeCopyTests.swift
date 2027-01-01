import Foundation
import PengkiKit
import Testing
@testable import PengkiApp

@Suite("Xcode copy")
struct XcodeCopyTests {
    /// 2026-10-14, 15:06 in UTC.
    private let now = Date(timeIntervalSince1970: 1_792_000_000)

    @Test(arguments: [
        (0.1, "opened 2 hours ago", "Last opened on 2026-10-14."),
        (1, "opened yesterday", "Last opened on 2026-10-13, 1 day ago."),
        (98, "opened 3 months ago", "Last opened on 2026-07-08, 98 days ago."),
        (nil, "last opened unknown", "Spotlight doesn't know when it was last opened."),
    ] as [(Double?, String, String)])
    func `a row says how long ago it was opened, and the inspector the day`(days: Double?, row: String, usage: String) {
        let date = days.map { self.now.addingTimeInterval(-$0 * 24 * 3600) }
        let xcode = InstalledXcode(
            path: "/X",
            version: "27",
            build: "1",
            kilobytes: 9,
            lastOpened: date,
            isSelected: false,
        )
        #expect(xcode.lastUse(now: self.now) == row)
        #expect(xcode.usage(now: self.now) == usage)
    }
}
