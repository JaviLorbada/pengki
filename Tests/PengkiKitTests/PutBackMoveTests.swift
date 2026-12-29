import Foundation
import Synchronization
import Testing
@testable import PengkiKit

/// Put Back checks the paths, and the Trash then moves by path: what changes
/// in between must not take a folder elsewhere, nor bring back another one.
@Suite("Something changing right before Put Back moves a folder")
struct PutBackMoveTests {
    /// Who puts the folder back: the person, or a clean that moved another
    /// folder than the one it checked.
    enum Asker: CaseIterable {
        case person
        case clean
    }

    private let mac = FakeMac()

    private var home: FakeHome {
        self.mac.home
    }

    private var derivedData: String {
        self.home.path(FakeHome.derivedData)
    }

    private var trashed: String {
        "\(self.mac.tools.trashFolder)/DerivedData"
    }

    /// Cleans DerivedData and has it put back, with `change` run right before
    /// the only move, and `changeAfter` right after. Says whether it came back, and how many places the person
    /// is told hold something else.
    private func putBack(
        for asker: Asker,
        change: @escaping @Sendable () throws -> Void = {},
        changeAfter: @escaping @Sendable (String) throws -> Void = { _ in },
    ) async throws -> (isBack: Bool, strays: Int) {
        self.home.fill("\(self.derivedData)/App-abc")
        let scan = try self.mac.engine()
        var tools = scan.tools
        let moves = Mutex(0)
        tools.trash = HookedTrash(
            trash: FolderTrash(folder: self.mac.tools.trashFolder),
            onTrash: { [home] path in
                guard asker == .clean else {
                    return
                }

                try FileManager.default.removeItem(atPath: path)
                home.fill("\(path)/App-abc")
            },
            onPutBack: { _ in
                moves.withLock { $0 += 1 }
                try change()
            },
            onMovedBack: changeAfter,
        )
        let engine = try Engine(config: scan.config, tools: tools)
        let result = try #require(await engine.scan().collected().result(.derivedData))
        let path = try #require(result.paths.first)
        let outcome = await engine.clean(result, mode: .trash)
        defer { #expect(moves.withLock(\.self) == 1) }
        switch asker {
        case .person:
            try #require(outcome.removed.map(\.original) == [path])
            let putBack = await engine.putBack(outcome)
            #expect(putBack.failed == (putBack.restored.isEmpty ? [path] : []))
            return (putBack.restored == [path], putBack.strays.count)
        case .clean:
            try #require(outcome.skipped == [path])
            let stray = "Something else, probably from the Trash, is now at \(engine.policy.tilde(path))."
            return (
                !outcome.warnings.contains { $0.contains("couldn't be put back") },
                outcome.warnings.count { $0.contains(stray) },
            )
        }
    }

    /// Moves `folder` to `elsewhere` and leaves a link to it, then checks that
    /// what was put back didn't follow it.
    private func expectNotFollowed(_ folder: String, to elsewhere: String, asker: Asker) async throws {
        let linked = self.home.path(folder)
        let (isBack, strays) = try await self.putBack(for: asker) { [home] in
            try FileManager.default.moveItem(atPath: linked, toPath: elsewhere)
            home.symlink(elsewhere, at: linked)
        }

        #expect(!isBack)
        #expect(!self.home.exists(self.derivedData))
        #expect(self.home.isDirectory("\(self.trashed)/App-abc"))
        #expect(strays == 0)
    }

    @Test(arguments: Asker.allCases, ["Library/Developer/Xcode", "Library/Developer"])
    func `a folder above it that turns into a link takes it nowhere outside home`(
        asker: Asker,
        folder: String,
    ) async throws {
        try await self.expectNotFollowed(folder, to: self.home.outside("Elsewhere"), asker: asker)
    }

    @Test(arguments: ["Library/Developer/Xcode", "Library/Developer"])
    func `nor anywhere else inside home`(folder: String) async throws {
        try await self.expectNotFollowed(folder, to: self.home.path("Elsewhere"), asker: .person)
    }

    /// Moving it back to the Trash would go by name as well, and could take
    /// something nobody checked.
    @Test(arguments: Asker.allCases)
    func `another folder under its name in the Trash stays where it lands, and is told of`(asker: Asker) async throws {
        let (isBack, strays) = try await self.putBack(for: asker) { [home, trashed] in
            try FileManager.default.moveItem(atPath: trashed, toPath: home.path("Taken"))
            home.fill("\(trashed)/Other")
        }

        #expect(!isBack)
        #expect(strays == 1)
        #expect(FileSystem.childNames(self.derivedData) == ["Other"])
        #expect(self.home.isDirectory(self.home.path("Taken/App-abc")))
        #expect(!self.home.exists(self.trashed))
    }

    @Test(arguments: Asker.allCases)
    func `one that isn't seen there after the move doesn't count as back`(asker: Asker) async throws {
        let (isBack, strays) = try await self.putBack(for: asker, changeAfter: {
            try FileManager.default.removeItem(atPath: $0)
        })

        #expect(!isBack)
        #expect(strays == 0)
    }

    @Test(arguments: Asker.allCases)
    func `an empty folder that takes its place stays`(asker: Asker) async throws {
        let (isBack, strays) = try await self.putBack(for: asker) { [home, derivedData] in
            home.mkdir(derivedData)
        }

        #expect(!isBack)
        #expect(FileSystem.childNames(self.derivedData).isEmpty)
        #expect(self.home.isDirectory("\(self.trashed)/App-abc"))
        #expect(strays == 0)
    }
}
