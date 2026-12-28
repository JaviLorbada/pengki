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

    /// Cleans DerivedData and has it put back, with `change` run once, right
    /// before the move. Says whether it came back.
    private func putBack(for asker: Asker, change: @escaping @Sendable () throws -> Void) async throws -> Bool {
        self.home.fill("\(self.derivedData)/App-abc")
        let scan = try self.mac.engine()
        var tools = scan.tools
        let isChanged = Mutex(false)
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
                guard isChanged.withLock({ isChanged in
                    defer { isChanged = true }
                    return !isChanged
                }) else {
                    return
                }

                try change()
            },
        )
        let engine = try Engine(config: scan.config, tools: tools)
        let result = try #require(await engine.scan().collected().result(.derivedData))
        let path = try #require(result.paths.first)
        let outcome = await engine.clean(result, mode: .trash)
        switch asker {
        case .person:
            try #require(outcome.removed.map(\.original) == [path])
            return await engine.putBack(outcome).restored == [path]
        case .clean:
            try #require(outcome.skipped == [path])
            return !outcome.warnings.contains { $0.contains("couldn't be put back") }
        }
    }

    /// Moves `folder` to `elsewhere` and leaves a link to it, then checks that
    /// what was put back didn't follow it.
    private func expectNotFollowed(_ folder: String, to elsewhere: String, asker: Asker) async throws {
        let linked = self.home.path(folder)
        let isBack = try await self.putBack(for: asker) { [home] in
            try FileManager.default.moveItem(atPath: linked, toPath: elsewhere)
            home.symlink(elsewhere, at: linked)
        }

        #expect(!isBack)
        #expect(!self.home.exists(self.derivedData))
        #expect(self.home.isDirectory("\(self.trashed)/App-abc"))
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

    @Test(arguments: Asker.allCases)
    func `an empty folder that takes its place stays`(asker: Asker) async throws {
        let isBack = try await self.putBack(for: asker) { [home, derivedData] in
            home.mkdir(derivedData)
        }

        #expect(!isBack)
        #expect(FileSystem.childNames(self.derivedData).isEmpty)
        #expect(self.home.isDirectory("\(self.trashed)/App-abc"))
    }
}
