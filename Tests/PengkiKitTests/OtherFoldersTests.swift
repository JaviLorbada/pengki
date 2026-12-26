import Foundation
import Synchronization
import Testing
@testable import PengkiKit

/// The folders in the default DerivedData that are neither a shared cache nor
/// a project's, which the inspector lists as "Other".
@Suite("DerivedData's other folders")
struct OtherFoldersTests {
    private let mac = FakeMac()
    private var home: FakeHome {
        self.mac.home
    }

    /// Two folders of different sizes, a loose file, a link and a project.
    private func scanned() async throws -> (Engine, ItemResult, large: String, small: String) {
        let folder = self.home.path(FakeHome.derivedData)
        self.home.writeZeros("\(folder)/SymbolCache.noindex/blob", kilobytes: 256)
        self.home.writeZeros("\(folder)/SDKStatCaches.noindex/blob", kilobytes: 64)
        self.home.writeZeros("\(folder)/loose.zip", kilobytes: 32)
        self.home.symlink(self.home.fill(self.home.path("Elsewhere")), at: "\(folder)/Link")
        self.home.makeDerivedData(
            "\(folder)/Atlas-abc",
            workspace: self.home.path("Workspace/Atlas/Atlas.xcodeproj"),
            lastAccessed: nil,
        )
        let engine = try self.mac.engine()
        let result = try #require(await engine.scan().collected().result(.derivedData))
        let resolved = try #require(result.paths.first)
        return (engine, result, "\(resolved)/SymbolCache.noindex", "\(resolved)/SDKStatCaches.noindex")
    }

    @Test
    func `the scan keeps what each folder takes, and Other frees that, not the loose files`() async throws {
        let (_, result, large, small) = try await self.scanned()
        let breakdown = try #require(result.derivedData)
        let folders = try #require(breakdown.otherFolders)
        #expect(Set(folders.keys) == [large, small])
        #expect(try #require(folders[large]) > #require(folders[small]))
        #expect(result.kilobytes(of: .other) == folders.values.reduce(0, +))
        #expect(breakdown.otherKilobytes >= result.kilobytes(of: .other) + 32)
        #expect(breakdown.totalKilobytes == result.kilobytes)
    }

    @Test
    func `when one folder can't go, the other counts, leaves the result and comes back`() async throws {
        let (engine, result, large, small) = try await self.scanned()
        // A folder no one can write to can't move to another one.
        unsafe chmod(small, 0o555)
        defer { unsafe chmod(small, 0o755) }

        let outcome = await engine.clean([.other], of: result, mode: .trash)
        #expect(outcome.cleaned == [.folder(large)])
        #expect(outcome.outcome.failed == [small])
        let left = result.removing(outcome.cleaned)
        #expect(left.kilobytes == result.kilobytes - result.kilobytes(of: .folder(large)))
        #expect(left.derivedData?.totalKilobytes == left.kilobytes)
        #expect(left.kilobytes(of: .other) == result.kilobytes(of: .folder(small)))

        let putBack = await engine.putBack(outcome.outcome)
        #expect(self.home.exists(large))
        #expect(left.restoring(outcome.restored(by: putBack), from: result) == result)
    }

    @Test
    func `the loose files stay on the result until all of DerivedData goes`() async throws {
        let (engine, result, _, _) = try await self.scanned()
        let breakdown = try #require(result.derivedData)

        let outcome = await engine.clean([.other], of: result, mode: .delete)
        let left = result.removing(outcome.cleaned)
        #expect(left.kilobytes(of: .other) == 0)
        #expect(left.derivedData?.otherKilobytes == breakdown.otherKilobytes - result.kilobytes(of: .other))
        #expect(left.derivedData?.otherKilobytes ?? 0 >= 32)
        #expect(result.emptied.kilobytes == 0)
        #expect(result.emptied.derivedData?.totalKilobytes == 0)
    }

    @Test
    func `a folder already gone leaves the result without counting, and one now a project's stays`() async throws {
        let (engine, result, large, small) = try await self.scanned()
        try FileManager.default.removeItem(atPath: large)
        self.home.makeDerivedData(small, workspace: self.home.path("Workspace/New/New.xcodeproj"), lastAccessed: nil)

        let outcome = await engine.clean([.other], of: result, mode: .delete)
        #expect(outcome.gone == [.folder(large)])
        #expect(outcome.cleaned.isEmpty)
        #expect(self.home.exists(small))
    }

    @Test
    func `a project that takes a gone folder's place while Other is cleaned stays`() async throws {
        let (engine, result, large, small) = try await self.scanned()
        try FileManager.default.removeItem(atPath: large)
        let isMade = Mutex(false)

        // `small` goes first: the project appears before the clean gets to `large`.
        let outcome = await engine.clean([.other], of: result, mode: .delete) { [home] _ in
            isMade.withLock { made in
                if !made {
                    home.makeDerivedData(large, workspace: home.path("Workspace/New/New.xcodeproj"), lastAccessed: nil)
                    made = true
                }
            }
        }
        #expect(isMade.withLock { $0 })
        #expect(outcome.cleaned == [.folder(small)])
        #expect(outcome.gone == [.folder(large)])
        #expect(self.home.exists("\(large)/info.plist"))
    }

    @Test
    func `a folder that can't be looked at isn't gone, and the clean says why`() async throws {
        let (engine, result, large, small) = try await self.scanned()
        let folder = FileSystem.dirname(large)
        unsafe chmod(folder, 0o000)
        let outcome = await engine.clean([.other], of: result, mode: .delete)
        unsafe chmod(folder, 0o755)
        #expect(outcome.gone.isEmpty)
        #expect(Set(outcome.outcome.failed) == [large, small])
        #expect(!outcome.outcome.warnings.isEmpty)
    }

    @Test
    func `a folder gone while Other is listed is told once, and a project in its place stays`() async throws {
        let (_, result, large, small) = try await self.scanned()
        let files = FlakyFileSystem { path in
            if path == large {
                try? FileManager.default.removeItem(atPath: large)
            }
        }
        let engine = try self.mac.engine(files: files)

        // `small` goes first: the project appears before the clean gets to `large`.
        let outcome = await engine.clean([.other], of: result, mode: .delete) { [home] _ in
            home.makeDerivedData(large, workspace: home.path("Workspace/New/New.xcodeproj"), lastAccessed: nil)
        }
        #expect(outcome.cleaned == [.folder(small)])
        #expect(outcome.outcome.gone == [large])
        #expect(self.home.exists("\(large)/info.plist"))
    }

    @Test
    func `a folder that can be looked at again while Other is cleaned stays`() async throws {
        var (engine, result, _, small) = try await self.scanned()
        // Outside DerivedData, so it can be locked while the others go.
        let workspace = try #require(FileSystem.physicalDirectory(self.home.path("Workspace")))
        let locked = "\(workspace)/Locked"
        self.home.fill("\(locked)/Old")
        result.derivedData?.otherFolders?["\(locked)/Old"] = 1
        unsafe chmod(locked, 0o000)

        let outcome = await engine.clean([.other], of: result, mode: .delete) { _ in
            unsafe chmod(locked, 0o755)
        }
        #expect(outcome.cleaned.contains(.folder(small)))
        #expect(outcome.outcome.failed == ["\(locked)/Old"])
        #expect(self.home.exists("\(locked)/Old"))
    }

    @Test
    func `a folder put back after all of DerivedData was gone counts, and can go again`() async throws {
        let (_, result, large, _) = try await self.scanned()
        let restored = result.emptied.restoring([.folder(large)], from: result)
        #expect(restored.kilobytes == result.kilobytes(of: .folder(large)))
        #expect(restored.kilobytes(of: .folder(large)) == restored.kilobytes)
        #expect(restored.removing([.folder(large)]).kilobytes == 0)
    }

    @Test
    func `a scan saved before the folders were kept still loads, and Other is all of the rest`() throws {
        let json = #"""
        { "compilationCacheKilobytes": 1, "moduleCacheKilobytes": 2, "otherKilobytes": 3, "projects": [] }
        """#
        let breakdown = try JSONDecoder().decode(DerivedDataBreakdown.self, from: Data(json.utf8))
        #expect(breakdown.otherFolders == nil)
        #expect(breakdown.kilobytes(of: .other) == 3)
        #expect(breakdown.removing([.other]).otherKilobytes == 0)
    }
}
