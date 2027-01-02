import Foundation
import Testing
@testable import PengkiKit

@Suite("Which programs have a file open")
struct ProgramsUsingTests {
    @Test
    func `a program with a file in it open is named until it ends, and an open folder isn't one`() async throws {
        let home = FakeHome()
        let folder = try #require(FileSystem.physicalDirectory(home.fill(home.path("Work/Trip"))))
        home.write("\(folder)/notes.txt", "a")
        #expect(await LiveOpenFiles().programs(using: folder).isEmpty)

        // Waits with the file open as its input, from another folder.
        let reader = Process()
        reader.executableURL = URL(filePath: "/usr/bin/tail")
        reader.arguments = ["-f", "\(folder)/notes.txt"]
        reader.standardOutput = Pipe()
        try reader.run()
        defer { reader.terminate() }
        try await self.wait { await !LiveOpenFiles().programs(using: folder).isEmpty }
        #expect(await LiveOpenFiles().programs(using: folder) == ["tail"])
        #expect(await LiveOpenFiles().programs(using: "\(folder)/notes.txt") == ["tail"])
        #expect(await LiveOpenFiles().programs(using: "\(folder)/note").isEmpty)
        // Not `waitUntilExit()`, which can wait for ever on another thread
        // than the one that started it, as after an `await`.
        reader.terminate()
        try await self.wait { await LiveOpenFiles().programs(using: folder).isEmpty }
        #expect(await LiveOpenFiles().programs(using: folder).isEmpty)
    }

    /// Waits until `isDone`, for 20 seconds at most.
    private func wait(until isDone: () async -> Bool) async throws {
        let deadline = Date(timeIntervalSinceNow: 20)
        while await !isDone(), Date() < deadline {
            try await Task.sleep(for: .milliseconds(20))
        }
    }
}
