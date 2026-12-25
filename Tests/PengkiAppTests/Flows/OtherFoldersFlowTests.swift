import Foundation
import PengkiKit
import Testing
@testable import PengkiApp

/// Cleaning "Other" in the default DerivedData folder, with the real models
/// on a fake home.
@MainActor
@Suite("Cleaning DerivedData's Other, end to end")
struct OtherFoldersFlowTests {
    private let fake = FakeApp()
    private let folder = "Library/Developer/Xcode/DerivedData"

    @Test
    func `when Other goes only partly, what went counts, leaves the row and comes back`() async throws {
        let went = self.fake.write(256, to: "\(self.folder)/SymbolCache.noindex")
        let stayed = self.fake.write(64, to: "\(self.folder)/SDKStatCaches.noindex")
        let app = await self.fake.scannedApp()
        let before = try #require(app.scan.rows[.derivedData]?.result)
        // A folder no one can write to can't move to another one.
        try FileManager.default.setAttributes([.posixPermissions: 0o555], ofItemAtPath: stayed)
        defer { try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: stayed) }

        app.marks.setMarked(.other, of: .derivedData, true)
        await app.cleaning.requestCleanParts(of: .derivedData)
        await Condition { app.cleaning.cleanNotice != nil }.met()
        #expect(app.cleaning.cleanNotice?.title == "Some things were left alone")
        #expect(!FileManager.default.fileExists(atPath: went))
        let freed = app.cleaning.trashedThisSession
        #expect(freed >= 256)
        #expect(app.scan.rows[.derivedData]?.kilobytes == before.kilobytes - freed)
        #expect(app.cleaning.lastPartsClean(of: .derivedData)?.summary == "1 part")
        #expect(app.marks.markedParts(of: .derivedData).isEmpty)

        await app.cleaning.putBackParts(of: .derivedData)
        #expect(FileManager.default.fileExists(atPath: went))
        #expect(app.scan.rows[.derivedData]?.result == before)
        #expect(app.cleaning.trashedThisSession == 0)
    }

    @Test
    func `a loose file doesn't count as cleaned, and Other leaves the list with its folders`() async throws {
        self.fake.write(64, to: "\(self.folder)/SymbolCache.noindex")
        let root = "\(self.fake.home.path)/\(self.folder)"
        FileManager.default.createFile(atPath: "\(root)/loose.zip", contents: Data(count: 32 * 1024))
        let app = await self.fake.scannedApp()
        let before = try #require(app.scan.rows[.derivedData]?.result)

        app.marks.setMarked(.other, of: .derivedData, true)
        await app.cleaning.requestCleanParts(of: .derivedData)
        await Condition { app.cleaning.lastPartsClean(of: .derivedData) != nil }.met()
        let left = try #require(app.scan.rows[.derivedData]?.result)
        #expect(left.kilobytes >= 32)
        #expect(app.cleaning.trashedThisSession == before.kilobytes - left.kilobytes)
        #expect(left.kilobytes(of: .other) == 0)
        app.overview.select(.derivedData)
        let inspector = AccessibilityTree(ItemInspectorView().environment(models: app), width: 320, height: 640)
        #expect(!inspector.all.contains { $0.label.hasPrefix("Other") })
    }

    @Test
    func `Other's folders already gone are said once, as the one part they were`() async throws {
        let folders = ["SymbolCache.noindex", "SDKStatCaches.noindex"].map {
            self.fake.write(64, to: "\(self.folder)/\($0)")
        }
        let app = await self.fake.scannedApp()
        for folder in folders {
            try FileManager.default.removeItem(atPath: folder)
        }

        app.marks.setMarked(.other, of: .derivedData, true)
        await app.cleaning.requestCleanParts(of: .derivedData)
        await Condition { app.cleaning.cleanNotice != nil }.met()
        #expect(app.cleaning.cleanNotice?.message
            == "Xcode DerivedData: 1 part already gone, so there was nothing to clean.")
        #expect(app.scan.rows[.derivedData]?.kilobytes == 0)
        #expect(app.marks.markedParts(of: .derivedData).isEmpty)
    }
}
