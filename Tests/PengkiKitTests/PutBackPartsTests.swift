import Foundation
import Testing
@testable import PengkiKit

/// Put Back for a part whose own parent went since: DerivedData goes as one
/// folder, so cleaning the rest of it takes the folder its parts were in.
@Suite("Putting parts back once the rest is gone")
struct PutBackPartsTests {
    private let mac = FakeMac()

    private var home: FakeHome {
        self.mac.home
    }

    /// DerivedData with two projects, scanned, and one of them in the Trash.
    private func trashedProject() async throws -> (Engine, ItemResult, PartsCleanOutcome, atlas: String) {
        for project in ["Atlas", "Fieldwork"] {
            self.home.makeDerivedData(
                self.home.path("\(FakeHome.derivedData)/\(project)-abc"),
                workspace: self.home.path("Workspace/\(project)/\(project).xcodeproj"),
                lastAccessed: nil,
            )
        }
        let engine = try self.mac.engine()
        let result = try #require(await engine.scan().collected().result(.derivedData))
        let atlas = try "\(#require(result.paths.first))/Atlas-abc"
        let outcome = await engine.clean([.folder(atlas)], of: result, mode: .trash)
        try #require(outcome.cleaned == [.folder(atlas)])
        return (engine, result, outcome, atlas)
    }

    @Test
    func `DerivedData is made again for a project that comes back to it, and holds nothing else`() async throws {
        let (engine, result, outcome, atlas) = try await self.trashedProject()
        let folder = FileSystem.dirname(atlas)
        #expect(await engine.clean(result, mode: .delete).removed.map(\.original) == [folder])
        #expect(!self.home.exists(folder))

        let putBack = await engine.putBack(outcome.outcome)
        #expect(putBack == PutBackOutcome(restored: [atlas], failed: []))
        #expect(self.home.isFile("\(atlas)/info.plist"))
        #expect(FileSystem.childNames(folder) == ["Atlas-abc"])
    }

    /// What can be in the way once DerivedData is gone.
    enum Obstacle: CaseIterable {
        case file
        case brokenLink
        case linkInsideHome
        case missingParent
        case parentLinkedOutside
        case parentLinkedInside
    }

    @Test(arguments: Obstacle.allCases)
    func `it isn't made again in anything's place, or where its own parent isn't as it was`(
        obstacle: Obstacle,
    ) async throws {
        let (engine, result, outcome, atlas) = try await self.trashedProject()
        let folder = FileSystem.dirname(atlas)
        let xcode = FileSystem.dirname(folder)
        _ = await engine.clean(result, mode: .delete)
        let elsewhere = self.home.path("Elsewhere")
        switch obstacle {
        case .file:
            self.home.write(folder, "theirs")
        case .brokenLink:
            self.home.symlink(elsewhere, at: folder)
        case .linkInsideHome:
            self.home.mkdir(elsewhere)
            self.home.symlink(elsewhere, at: folder)
        case .missingParent:
            try FileManager.default.removeItem(atPath: xcode)
        case .parentLinkedOutside:
            try FileManager.default.moveItem(atPath: xcode, toPath: self.home.outside("moved"))
            self.home.symlink(self.home.outside("moved"), at: xcode)
        case .parentLinkedInside:
            try FileManager.default.moveItem(atPath: xcode, toPath: elsewhere)
            self.home.symlink(elsewhere, at: xcode)
        }

        let putBack = await engine.putBack(outcome.outcome)
        #expect(putBack == PutBackOutcome(restored: [], failed: [atlas]))
        #expect(!self.home.exists(atlas))
        #expect(!self.home.exists("\(elsewhere)/Atlas-abc"))
        #expect(!self.home.exists("\(elsewhere)/DerivedData"))
        #expect(!self.home.exists(self.home.outside("moved/DerivedData")))
        #expect(self.home.exists(xcode) == (obstacle != .missingParent))
        // Still in the Trash.
        let trashed = try #require(outcome.outcome.removed.first?.trashed)
        #expect(self.home.isFile("\(trashed)/info.plist"))
    }

    @Test
    func `no folder is made for one whose Trash was emptied`() async throws {
        let (engine, result, outcome, atlas) = try await self.trashedProject()
        _ = await engine.clean(result, mode: .delete)
        try FileManager.default.removeItem(atPath: #require(outcome.outcome.removed.first?.trashed))

        #expect(await engine.putBack(outcome.outcome).failed == [atlas])
        #expect(!self.home.exists(FileSystem.dirname(atlas)))
    }

    /// `engine` on the same home, with a Trash that gives nothing back.
    private func refusing(_ engine: Engine) throws -> Engine {
        var tools = engine.tools
        tools.trash = RefusingTrash { _ in }
        return try Engine(config: engine.config, tools: tools)
    }

    @Test
    func `the folder made for one that couldn't come back goes again, and the next try makes it`() async throws {
        let (engine, result, outcome, atlas) = try await self.trashedProject()
        _ = await engine.clean(result, mode: .delete)

        #expect(try await self.refusing(engine).putBack(outcome.outcome).failed == [atlas])
        #expect(!self.home.exists(FileSystem.dirname(atlas)))
        #expect(await engine.putBack(outcome.outcome).restored == [atlas])
    }

    @Test
    func `a DerivedData that was there stays when a project couldn't come back, even empty`() async throws {
        let (engine, result, outcome, atlas) = try await self.trashedProject()
        _ = await engine.clean(result, mode: .delete)
        self.home.mkdir(FileSystem.dirname(atlas))

        #expect(try await self.refusing(engine).putBack(outcome.outcome).failed == [atlas])
        #expect(self.home.isDirectory(FileSystem.dirname(atlas)))
    }

    @Test
    func `a build folder's project isn't Pengki's to make again`() async throws {
        let project = "\(self.home.projects)/Atlas"
        self.home.touch("\(project)/Package.swift")
        self.home.fill("\(project)/.build/debug")
        let engine = try self.mac.engine()
        let result = try #require(await engine.scan().collected().result(.swiftpmBuilds))
        let build = try #require(result.paths.first)
        let outcome = await engine.clean([.folder(build)], of: result, mode: .trash)
        try FileManager.default.removeItem(atPath: project)

        #expect(await engine.putBack(outcome.outcome).failed == [build])
        #expect(!self.home.exists(project))
    }
}
