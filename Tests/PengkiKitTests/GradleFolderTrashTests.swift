import Foundation
import Testing
@testable import PengkiKit

@Suite("Moving a Gradle folder to the Trash")
struct GradleFolderTrashTests {
    private let mac = FakeMac()
    private let mounts = FakeMounts()
    private var home: FakeHome {
        self.mac.home
    }

    private func engine(trash: (any TrashService)? = nil) throws -> Engine {
        var tools = self.mac.tools.tools
        if let trash {
            tools.trash = trash
        }
        return try Engine(
            config: ScanConfig.fromEnvironment(self.home.environment),
            dependencies: Dependencies(tools: tools, mounts: self.mounts),
        )
    }

    /// Makes `~/.gradle/caches` beside someone's own settings, and gives its row.
    private func caches(_ engine: Engine) async throws -> AndroidEntry {
        self.home.write(self.home.path(".gradle/caches/modules-2/lib.jar"), "jar")
        self.home.write(self.home.path(".gradle/gradle.properties"), "secret")
        self.home.write(self.home.path(".gradle/init.d/mine.gradle"), "mine")
        return try #require(await engine.android().gradleCaches.first { $0.detail == "caches" })
    }

    /// Where it says it stayed, which has to be true.
    private func expectStays(_ removal: AndroidRemoval, _ reason: String) {
        guard case let .stayed(warning, _) = removal else {
            Issue.record("It went: \(removal)")
            return
        }

        #expect(warning.contains(reason))
        #expect(FileSystem.childNames(self.mac.tools.trashFolder).isEmpty)
    }

    @Test
    func `the folder goes alone, and comes back with what it held`() async throws {
        let engine = try self.engine()
        let entry = try await self.caches(engine)
        guard case var .moved(removed) = await engine.moveToTrash(entry) else {
            Issue.record("It stayed")
            return
        }

        #expect(FileSystem.childNames(self.home.path(".gradle")).sorted() == ["gradle.properties", "init.d"])
        #expect(self.home.isFile("\(self.mac.tools.trashFolder)/caches/modules-2/lib.jar"))
        #expect(await engine.putBack(&removed).restored == [entry.path])
        #expect(self.home.isFile(self.home.path(".gradle/caches/modules-2/lib.jar")))
    }

    @Test
    func `one Gradle made again stays, and the old one stays in the Trash`() async throws {
        let engine = try self.engine()
        let entry = try await self.caches(engine)
        guard case var .moved(removed) = await engine.moveToTrash(entry) else {
            Issue.record("It stayed")
            return
        }

        self.home.fill(self.home.path(".gradle/caches/new"))
        #expect(await engine.putBack(&removed).replaced == [entry.path])
        #expect(self.home.isDirectory(self.home.path(".gradle/caches/new")))
        #expect(self.home.isDirectory("\(self.mac.tools.trashFolder)/caches/modules-2"))
    }

    @Test
    func `one that is now a link to a folder elsewhere stays`() async throws {
        let engine = try self.engine()
        let entry = try await self.caches(engine)
        try FileManager.default.moveItem(atPath: entry.path, toPath: self.home.path("Moved"))
        self.home.symlink(self.home.path("Moved"), at: entry.path)
        await self.expectStays(engine.moveToTrash(entry), "it changed since the scan")
        #expect(self.home.isSymlink(entry.path))
    }

    @Test
    func `only a folder directly in Gradle's goes, and only as Gradle's`() async throws {
        let engine = try self.engine()
        let entry = try await self.caches(engine)
        self.home.fill(self.home.path("Documents/Work"))
        let others = [
            AndroidEntry(kind: .gradleCache, path: "\(entry.path)/modules-2", title: "", kilobytes: 0),
            AndroidEntry(kind: .gradleCache, path: self.home.path("Documents/Work"), title: "", kilobytes: 0),
            AndroidEntry(kind: .sdkPart, path: entry.path, title: "", kilobytes: 0),
        ]
        for other in others {
            await self.expectStays(engine.moveToTrash(other), "it changed since the scan")
            #expect(self.home.isDirectory(other.path))
        }
    }

    @Test
    func `one with another disk mounted in it stays`() async throws {
        let engine = try self.engine()
        let entry = try await self.caches(engine)
        self.mounts.mount(at: "\(entry.path)/disk")
        await self.expectStays(engine.moveToTrash(entry), "another disk is mounted in it")
        self.mounts.fail()
        await self.expectStays(engine.moveToTrash(entry), "couldn't tell whether another disk")
    }

    @Test
    func `one the Trash refuses stays, and one already gone says so`() async throws {
        let engine = try self.engine(trash: RefusingTrash { _ in })
        let entry = try await self.caches(engine)
        await self.expectStays(engine.moveToTrash(entry), "to the Trash: some of it is in use.")
        try FileManager.default.removeItem(atPath: entry.path)
        #expect(await engine.moveToTrash(entry) == .gone)
    }

    @Test
    func `cleaning everything leaves Gradle's folders alone`() async throws {
        let entry = try await self.caches(self.engine())
        _ = await self.mac.pengki(["--run", "--yes"])
        #expect(self.home.isFile("\(entry.path)/modules-2/lib.jar"))
    }

    @Test(arguments: [(Int32(0), true), (1, false), (2, nil)] as [(Int32, Bool?)])
    func `a daemon runs, doesn't, or can't be told`(status: Int32, isRunning: Bool?) async {
        let runner = RecordingRunner(output: "", status: status)
        #expect(await PgrepGradleUsers(runner: runner).isRunning(.daemon) == isRunning)
        #expect(runner.calls.allSatisfy { $0.first == "pgrep" })
    }

    @Test
    func `the question hears what runs and what can't be told`() async throws {
        let use = GradleUse(running: [.daemon], unknown: [.androidStudio])
        self.mac.tools.gradleUse = use
        #expect(try await self.engine().gradleUse() == use)
    }
}
