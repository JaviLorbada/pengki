import PengkiKit
import Testing
@testable import PengkiApp

@Suite("What the look for what else is big says")
struct LargeThingsSummaryTests {
    private func summary(_ paths: [String], _ reason: MissedFolder.Reason) -> LargeThingsSummary {
        LargeThingsSummary(
            foundNothing: false,
            missed: paths.map { MissedFolder(path: $0, reason: reason) },
            home: "/h",
        )
    }

    @Test
    func `it only says something when there is something to say`() {
        #expect(self.summary([], .wouldAsk).notes.isEmpty)
        #expect(self.summary([], .refused).refused == nil)
        #expect(LargeThingsSummary(foundNothing: true, missed: [], home: "/h").notes.count == 1)
    }

    @Test
    func `folders macOS would ask about come with how to include them, the best known first`() {
        let paths = ["/h/Library/Mail", "/h/Library/Group Containers", "/h/Downloads", "/h/Desktop", "/h/Documents"]
        let summary = self.summary(paths, .wouldAsk)
        #expect(summary.notes.first?.contains("in Desktop, Documents and 3 more folders,") == true)
        #expect(summary.notes.first?.contains("Full Disk Access") == true)
        #expect(summary.refused == nil)
    }

    @Test
    func `folders macOS refused are named, two and a count once there are more than three`() {
        #expect(self.summary(["/Library/B", "/h/A"], .refused)
            .refused == "macOS didn't let Pengki look in A and /Library/B.")
        let four = self.summary(["/h/A", "/h/B", "/h/C", "/h/D"], .refused)
        #expect(four.refused == "macOS didn't let Pengki look in A, B and 2 more folders.")
        #expect(four.notes.isEmpty)
    }
}
