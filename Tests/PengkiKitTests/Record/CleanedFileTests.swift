import Foundation
import Testing
@testable import PengkiKit

@Suite("The record of what was cleaned")
struct CleanedFileTests {
    private let home = FakeHome()
    private let now = Date(timeIntervalSince1970: 1_798_000_000)

    private func file() -> CleanedFile {
        CleanedFile(home: self.home.home, clock: FixedClock(date: self.now))
    }

    private func line(daysAgo: Double, of cleaned: Double? = nil, _ item: Item = .npmCache) -> CleanedLine {
        CleanedLine(
            date: self.now.addingTimeInterval(-daysAgo * 86400),
            putBack: cleaned.map { self.now.addingTimeInterval(-$0 * 86400) },
            item: item,
            kilobytes: 16,
            to: .trash,
            by: .app,
        )
    }

    /// Puts `text` at the end of the file, as another Pengki or a full disk would leave it.
    private func append(_ text: String, to file: CleanedFile) throws {
        let handle = try FileHandle(forWritingTo: file.url)
        try handle.seekToEnd()
        try handle.write(contentsOf: Data(text.utf8))
        try handle.close()
    }

    @Test
    func `a line says when, which item, how much, where to and who, and nothing else`() async throws {
        let file = self.file()
        #expect(file.url.path(percentEncoded: false)
            == self.home.path("Library/Application Support/Pengki/cleaned.jsonl"))
        try await file.add([self.line(daysAgo: 0)])
        #expect(try String(contentsOf: file.url, encoding: .utf8) == """

        {"atLeast":false,"by":"app","date":"2026-12-23T04:26:40Z","item":"npm-cache","kilobytes":16,"to":"trash",\
        "version":1}

        """)
    }

    @Test
    func `lines come back as they were, an unknown size as unknown`() async throws {
        let file = self.file()
        #expect(try await file.load() == CleanedHistory([]), "no file yet is nothing cleaned yet")
        let unknown = CleanedLine(date: self.now, item: .derivedData, kilobytes: nil, to: .trash, by: .app)
        let brew = CleanedLine(date: self.now, item: .homebrew, kilobytes: 9, atLeast: true, to: .forGood, by: .tool)
        try await file.add([self.line(daysAgo: 1)])
        try await file.add([unknown, brew])

        let history = try await self.file().load()
        #expect(history.lines == [self.line(daysAgo: 1), unknown, brew])
        #expect(history.lines.map(\.change) == [16, nil, 9])
        #expect(history.broken == 0 && history.newer == 0)
    }

    @Test
    func `a line goes after 90 days, and a Put Back with the clean it takes from`() async throws {
        let file = self.file()
        let kept = [self.line(daysAgo: 90.1), self.line(daysAgo: 89.9), self.line(daysAgo: 89, of: 89.8)]
        try await file.add([self.line(daysAgo: 95), kept[0], self.line(daysAgo: 0, of: 90.1)] + kept[1...])
        let history = try await file.load()
        #expect(history.lines == kept, "the last of the old ones says the record goes back further")
        #expect(history.began == kept[0].date)
        #expect(history.lines.map(\.change) == [16, 16, -16])
        #expect(history.lines.map(\.counted) == [90.1, 89.9, 89.8].map { self.now.addingTimeInterval(-$0 * 86400) })
    }

    @Test
    func `the oldest of the 90 days stays whole, also when the clocks went back since`() async throws {
        // From 1 October at midnight to the end of 29 December in Madrid.
        let midnight = Date(timeIntervalSince1970: 1_790_805_600)
        let clock = FixedClock(date: midnight + 90 * 86400 + 3599.5)
        let file = CleanedFile(home: self.home.home, clock: clock)
        try await file.add([CleanedLine(date: midnight + 0.75, item: .npmCache, kilobytes: 16, to: .trash, by: .app)])
        #expect(try await file.load().lines.map(\.date) == [midnight])
    }

    @Test
    func `a line is in even when the old ones can't go`() async throws {
        let lines = [self.line(daysAgo: 80), self.line(daysAgo: 79), self.line(daysAgo: 0)]
        try await self.file().add([lines[0], lines[1]])
        let in20Days = CleanedFile(home: self.home.home, clock: FixedClock(date: self.now + 20 * 86400))
        let folder = in20Days.url.deletingLastPathComponent().path(percentEncoded: false)
        let mode = { try FileManager.default.setAttributes([.posixPermissions: $0], ofItemAtPath: folder) }
        // As a full disk may, it takes a line but not the file that trimming writes.
        try mode(0o555)
        try await in20Days.add([lines[2]])
        try mode(0o755)
        #expect(try await in20Days.load().lines == lines)
        try await in20Days.add([])
        #expect(try await in20Days.load().lines == [lines[1], lines[2]], "the next time it can")
    }

    @Test
    func `a line cut short takes no other with it`() async throws {
        let file = self.file()
        try await file.add([self.line(daysAgo: 1)])
        try self.append(#"{"atLeast":false,"by":"app","da"#, to: file)
        try await file.add([self.line(daysAgo: 0)])
        let history = try await file.load()
        #expect(history.lines == [self.line(daysAgo: 1), self.line(daysAgo: 0)])
        #expect(history.broken == 1)
    }

    @Test(arguments: [
        (text: #"{"version":2,"when":"2027-01-01","what":"runtime","bytes":5}"#, newer: 1),
        (text: #"{"version":1,"date":"2026-12-22T00:00:00Z","item":"pip-cache","kilobytes":1}"#, newer: 1),
        (text: #"{"version":1}"#, newer: 0),
        (
            text: #"{"atLeast":false,"by":"app","date":"2026-12-","item":"npm-cache","to":"trash","version":1}"#,
            newer: 0,
        ),
        (text: #"{"atLeast":false,"by":"app","da"#, newer: 0),
    ])
    func `a newer Pengki's line, or a broken one, is told of and kept until a later one is too old`(
        text: String,
        newer: Int,
    ) async throws {
        try await self.file().add([self.line(daysAgo: 80)])
        try self.append("\(text)\n", to: self.file())
        try await self.file().add([self.line(daysAgo: 0)])

        let in20Days = CleanedFile(home: self.home.home, clock: FixedClock(date: self.now + 20 * 86400))
        try await in20Days.add([])
        let history = try await in20Days.load()
        #expect(history.lines == [self.line(daysAgo: 80), self.line(daysAgo: 0)])
        #expect(history.newer == newer)
        #expect(history.broken == 1 - newer)
        #expect(try String(contentsOf: in20Days.url, encoding: .utf8).contains("\(text)\n"))

        let in91Days = CleanedFile(home: self.home.home, clock: FixedClock(date: self.now + 91 * 86400))
        try await in91Days.add([])
        #expect(try await in91Days.load() == CleanedHistory(lines: [self.line(daysAgo: 0)]))
    }

    @Test
    func `the app and the tool lose no line when both add and trim at once`() async throws {
        // One each, as each has its own: the lock is between open files.
        let files = [self.file(), self.file()]
        let old = self.line(daysAgo: 91)
        try await withThrowingTaskGroup { group in
            for file in files {
                for item in Item.allCases {
                    for _ in 1...5 {
                        // The old one makes each of them trim.
                        group.addTask { try await file.add([old, self.line(daysAgo: 0, item)]) }
                    }
                }
            }
            try await group.waitForAll()
        }
        let history = try await files[0].load()
        #expect(history.broken == 0)
        #expect(history.lines.count { $0 == old } == 1)
        #expect(Dictionary(grouping: history.lines.filter { $0 != old }, by: \.item).mapValues(\.count)
            == Dictionary(uniqueKeysWithValues: Item.allCases.map { ($0, 10) }))
    }

    @Test
    func `a file that can't be read or written says so, never that nothing was cleaned`() async {
        let file = self.file()
        self.home.mkdir(file.url.path(percentEncoded: false))
        await #expect(throws: (any Error).self) { try await file.load() }
        await #expect(throws: (any Error).self) { try await file.add([self.line(daysAgo: 0)]) }
    }
}
