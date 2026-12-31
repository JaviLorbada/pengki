import Foundation
import Testing
@testable import PengkiKit

/// A build folder with an Xcode archive goes when someone picks it, having
/// been told of the archive, and only to the Trash.
@Suite("Cleaning a build folder with an Xcode archive")
struct ArchiveCleanTests {
    private let mac = FakeMac()
    private let project: String
    private let build: String
    private let archive: String

    init() {
        let home = FileSystem.physicalDirectory(self.mac.home.home) ?? self.mac.home.home
        self.project = "\(home)/Workspace/App"
        self.build = "\(self.project)/build"
        self.archive = "\(self.build)/ios/App.xcarchive"
        self.mac.home.touch("\(self.project)/Package.swift")
        self.mac.home.fillXcodeBuild(self.build)
        self.makeArchive(made: "2026-10-19T08:00:00Z")
    }

    /// An archive that got into the folder after the scan.
    enum Newcomer: CaseIterable {
        case elsewhere
        /// Written over the one the scan named, on another day.
        case samePath
        /// In the place of one that didn't say its day, and as silent about it.
        case samePathUndated
    }

    /// The archive a script leaves, made on `day`, unless it doesn't say.
    private func makeArchive(made day: String?) {
        self.mac.home.fill("\(self.archive)/dSYMs")
        guard let day else {
            return
        }

        self.mac.home.write("\(self.archive)/Info.plist", """
        <plist version="1.0"><dict><key>CreationDate</key><date>\(day)</date></dict></plist>
        """)
    }

    /// Puts an archive that doesn't say its day in the place of the one there.
    private func replaceWithUndated() throws {
        try FileManager.default.removeItem(atPath: self.archive)
        self.makeArchive(made: nil)
    }

    /// The item as a scan that found only this folder would leave it.
    private func result(worktree: String? = nil) -> ItemResult {
        ItemResult(
            item: .xcodeBuilds,
            paths: [],
            kilobytes: 0,
            location: "",
            folderKilobytes: [:],
            worktrees: worktree.map { [self.build: $0] },
            uncounted: [UncountedFolder(path: self.build, kilobytes: 9, archives: [XcodeArchive(at: self.archive)])],
        )
    }

    @Test(arguments: [CleanMode.trash, .delete])
    func `picked, it goes to the Trash whatever the mode, and comes back whole`(mode: CleanMode) async throws {
        let engine = try self.mac.engine()
        let result = self.result()
        #expect(result.uncounted?[0].archives[0].created == Date(timeIntervalSince1970: 1_792_396_800))

        let outcome = await engine.clean([.folder(self.build)], of: result, mode: mode)
        #expect(outcome.cleaned == [.folder(self.build)])
        #expect(outcome.outcome.canPutBack)
        #expect(!self.mac.home.exists(self.build))

        let putBack = await engine.putBack(outcome.outcome)
        #expect(putBack.restored == [self.build])
        #expect(self.mac.home.isFile("\(self.archive)/dSYMs/file"))

        let line = try #require(outcome.outcome.line(of: result, by: .app, at: Date()))
        #expect(line.to == .trash)
        #expect(!line.atLeast)
        let back = outcome.outcome.lines(for: putBack, by: .app, at: Date())
        #expect([line.change] + back.map(\.change) == [9, -9], "the record has it too, at its own size")
    }

    @Test(arguments: [CleanMode.trash, .delete])
    func `cleaning the item leaves it`(mode: CleanMode) async throws {
        let outcome = try await self.mac.engine().clean(self.result(), mode: mode)
        #expect(outcome.foundNothing)
        #expect(self.mac.home.exists(self.archive))
    }

    @Test(arguments: Newcomer.allCases)
    func `an archive made since the scan keeps it, at the same path too`(_ newcomer: Newcomer) async throws {
        if newcomer == .samePathUndated {
            try self.replaceWithUndated()
        }
        let result = self.result()
        switch newcomer {
        case .elsewhere:
            self.mac.home.fill("\(self.build)/Second.xcarchive")
        case .samePath:
            self.makeArchive(made: "2026-10-20T08:00:00Z")
        case .samePathUndated:
            try self.replaceWithUndated()
        }

        let outcome = try await self.mac.engine().clean([.folder(self.build)], of: result, mode: .trash)
        let name = newcomer == .elsewhere ? "Second.xcarchive" : "ios/App.xcarchive"
        #expect(outcome.outcome.warnings == [
            "Skipped \(self.build): it holds an Xcode archive, \(name). Move the archive out to clean this folder.",
        ])
        #expect(self.mac.home.exists(self.archive))
    }

    @Test
    func `one that doesn't say its day goes too, also as a saved scan named it`() async throws {
        try self.replaceWithUndated()
        let named = self.result()
        #expect(named.uncounted?[0].archives[0].created == nil)

        let saved = try JSONDecoder().decode(ItemResult.self, from: JSONEncoder().encode(named))
        let outcome = try await self.mac.engine().clean([.folder(self.build)], of: saved, mode: .trash)
        #expect(outcome.cleaned == [.folder(self.build)])
        #expect(outcome.outcome.canPutBack)
    }

    @Test
    func `one in a worktree stays when a build may have started since`() async throws {
        let outcome = try await self.mac.engine().clean(
            [.folder(self.build)],
            of: self.result(worktree: "feature"),
            mode: .trash,
        )
        #expect(outcome.outcome.skipped == [self.build])
        #expect(outcome.outcome.warnings.first?.contains("it changed in the last 2 hours") == true)
    }
}
