import Foundation
import PengkiKit
import Testing
@testable import PengkiApp

/// Put Back while the disk the Trash is on is away, with the real models on a
/// fake home.
@MainActor
@Suite("Put Back with the Trash's disk away, end to end")
struct PutBackDiskAwayFlowTests {
    private let fake = FakeApp()

    @Test
    func `what was cleaned before the scan stays to put back, and comes once the disk is there again`() async throws {
        let folder = self.fake.write(64, to: ".npm/_cacache")
        let app = await self.fake.scannedApp()
        await app.cleaning.requestClean([.npmCache])
        await Condition { app.scan.rows[.npmCache]?.state == .cleaned && !app.scan.isCleaning }.met()
        await app.scan.scanAndWait()

        // The Trash is behind a link, and what it leads to isn't there.
        let trash = "\(self.fake.home.root)/Trash"
        let disk = "\(self.fake.home.root)/disk"
        try FileManager.default.moveItem(atPath: trash, toPath: "\(disk)-away")
        try FileManager.default.createSymbolicLink(atPath: trash, withDestinationPath: disk)
        try await app.cleaning.putBack(#require(app.cleaning.earlierCleans(of: .npmCache).first), of: .npmCache)
        #expect(app.cleaning.cleanNotice?.message.hasPrefix("The folder that held them changed") == true)
        #expect(app.cleaning.earlierCleans(of: .npmCache).count == 1)

        try FileManager.default.moveItem(atPath: "\(disk)-away", toPath: disk)
        try await app.cleaning.putBack(#require(app.cleaning.earlierCleans(of: .npmCache).first), of: .npmCache)
        #expect(FileManager.default.fileExists(atPath: "\(folder)/blob"))
        #expect(app.cleaning.earlierCleans(of: .npmCache).isEmpty)
    }
}
