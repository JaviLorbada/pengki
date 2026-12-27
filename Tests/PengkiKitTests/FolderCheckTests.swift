import Foundation
import Testing
@testable import PengkiKit

@Suite("Looking through a folder Xcode didn't make, before the question")
struct FolderCheckTests {
    private let mac = FakeMac()
    private var home: FakeHome {
        self.mac.home
    }

    /// The scan of `Developer`, Xcode's location, and Notes in it.
    private func scanned() async throws -> (Engine, ItemResult, notes: UnrecognizedFolder) {
        self.mac.tools.customDerivedData = self.home.path("Developer")
        self.home.fill(self.home.path("Developer/Notes/Old"))
        let engine = try self.mac.engine(includeExtras: false)
        let result = try #require(await engine.scan().collected().result(.derivedData))
        return try (engine, result, #require(result.unrecognized?.first))
    }

    /// Puts another folder where Notes was, which is still somewhere else.
    private static func replace(_ notes: UnrecognizedFolder, in home: FakeHome) {
        try? FileManager.default.moveItem(atPath: notes.path, toPath: home.path("Moved"))
        home.fill("\(notes.path)/New")
    }

    @Test
    func `another folder that takes its place after the question stays, and it says so`() async throws {
        let (engine, result, notes) = try await self.scanned()
        let told = await engine.check(notes)
        #expect(told.repository == .notFound)
        Self.replace(notes, in: self.home)

        let outcome = await engine.clean(notes, of: result, told: told)
        #expect(outcome.skipped == [notes.path])
        #expect(outcome.warnings.contains { $0.contains("another folder took its place since Pengki asked") })
        #expect(self.home.isDirectory("\(notes.path)/New"))
    }

    @Test
    func `another folder that takes its place during the search leaves it unknown`() async throws {
        let (engine, result, notes) = try await self.scanned()
        let told = await engine.check(notes, walker: HookedWalk { [home] in
            Self.replace(notes, in: home)
        })
        #expect(told == FolderCheck())
        #expect(await engine.clean(notes, of: result, told: told).skipped == [notes.path])
    }

    @Test
    func `it tells one already gone from one it can't look at`() async throws {
        let (engine, _, notes) = try await self.scanned()
        #expect(await !engine.check(notes).isGone)
        let developer = self.home.path("Developer")
        unsafe chmod(developer, 0)
        #expect(await !engine.check(notes).isGone)
        unsafe chmod(developer, 0o755)
        try FileManager.default.removeItem(atPath: notes.path)
        #expect(await engine.check(notes).isGone)
    }

    /// The look at the folder may never return, on a volume that doesn't
    /// answer, so a stopped check doesn't wait for one.
    @Test
    func `a stopped check doesn't look at the folder again, even to say it is gone`() async throws {
        let (engine, _, notes) = try await self.scanned()
        try FileManager.default.removeItem(atPath: notes.path)
        let check = Task {
            while !Task.isCancelled {
                await Task.yield()
            }
            return await engine.check(notes)
        }
        check.cancel()
        #expect(await check.value == FolderCheck())
    }
}
