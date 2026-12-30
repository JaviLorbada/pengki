import Foundation
import PengkiKit
import Testing
@testable import PengkiApp

/// Put Back into a DerivedData that Xcode made again since it went, with the
/// real models on a fake home.
@MainActor
@Suite("Put Back into a DerivedData made again, end to end")
struct PutBackIntoDerivedDataFlowTests {
    private let fake = FakeApp()

    @Test
    func `a project from before the scan can, once the rest was tried and stayed in the Trash`() async throws {
        let derivedData = "Library/Developer/Xcode/DerivedData"
        let atlas = self.fake.write(32, to: "\(derivedData)/Atlas-abc")
        FileManager.default.createFile(atPath: "\(atlas)/info.plist", contents: Data("""
        <?xml version="1.0" encoding="UTF-8"?>
        <plist version="1.0"><dict><key>WorkspacePath</key>\
        <string>\(self.fake.home.path)/Workspace/Atlas/Atlas.xcodeproj</string></dict></plist>
        """.utf8))
        self.fake.write(64, to: "\(derivedData)/ModuleCache.noindex")
        let app = await self.fake.scannedApp()
        let folder = try #require(app.scan.rows[.derivedData]?.result?.paths.first)
        let project = "\(folder)/Atlas-abc"
        app.marks.setMarked(.folder(project), of: .derivedData, true)
        await app.cleaning.requestCleanParts(of: .derivedData)
        await Condition { app.cleaning.lastPartsClean(of: .derivedData) != nil && !app.scan.isCleaning }.met()
        await app.scan.scanAndWait()
        await app.cleaning.requestClean([.derivedData])
        await Condition { app.scan.rows[.derivedData]?.state == .cleaned && !app.scan.isCleaning }.met()
        let new = self.fake.write(16, to: "\(derivedData)/ModuleCache.noindex")

        await app.cleaning.putBack(.derivedData)
        #expect(app.cleaning.cleanNotice == .notPutBack([], replaced: [app.scan.tilde(folder)]))
        let clean = try #require(app.cleaning.earlierCleans(of: .derivedData).first)
        await app.cleaning.putBack(clean, of: .derivedData)
        #expect([atlas, new].allSatisfy { FileManager.default.fileExists(atPath: "\($0)/blob") })
        #expect(app.scan.rows[.derivedData]?.result?.derivedData?.projects.map(\.folder) == [project])
    }
}
