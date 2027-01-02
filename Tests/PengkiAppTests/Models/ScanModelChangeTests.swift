import Foundation
import PengkiKit
import Testing
@testable import PengkiApp

@MainActor
@Suite("A folder that moves, and what a scan listed in it")
struct ScanModelChangeTests {
    private let fake = FakeApp()

    private func move(_ path: String, to other: String) -> Bool {
        (try? FileManager.default.moveItem(atPath: path, toPath: other)) != nil
    }

    @Test
    func `no total counts a cache that went along, and it counts again once back`() async throws {
        let work = "\(self.fake.home.path)/Work"
        self.fake.write(200, to: "Work/Trip/.build")
        self.fake.write(100, to: "Work/Other/.build")
        for package in ["Trip", "Other"] {
            FileManager.default.createFile(atPath: "\(work)/\(package)/Package.swift", contents: Data())
        }
        let scan = self.fake.scanModel(projectFolders: work)
        var measured: [Item] = []
        scan.onMeasuringAgain = { measured.append($0) }
        scan.scan()
        await Condition { !scan.isScanTaskRunning && scan.lastScan != nil }.met()
        let policy = try #require(scan.policy)
        let trip = "\(policy.homeReal)/Work/Trip"
        let aside = "\(self.fake.home.root)/aside"
        #expect(scan.rows[.swiftpmBuilds]?.kilobytes == 300)

        let listed = scan.listed(inside: trip)
        #expect(listed == ListedInside(items: [.swiftpmBuilds]))
        #expect(scan.listed(inside: "\(policy.homeReal)/Wor") == ListedInside(), "a name's start isn't a folder")
        var canClean = true
        var canScan = true
        var started = true
        let went = await scan.change(listed) { _ in
            canClean = scan.canBeginCleaning
            canScan = scan.canScanOrStop
            // As the daily scan and the Shortcuts action do.
            scan.scan()
            started = scan.isScanning
            return self.move(trip, to: aside)
        }
        #expect(went && !canClean && !canScan && !started, "no clean and no scan starts meanwhile")
        #expect(scan.rows[.swiftpmBuilds]?.kilobytes == 100)
        let cameBack = await scan.change(listed) { _ in self.move(aside, to: trip) }
        #expect(cameBack)
        #expect(scan.rows[.swiftpmBuilds]?.kilobytes == 300)
        #expect(measured == [.swiftpmBuilds, .swiftpmBuilds])
    }

    @Test
    func `a folder git can't answer for any more leaves the total, and a note says so once`() async throws {
        let work = "\(self.fake.home.path)/Work"
        for package in ["Trip", "Other"] {
            self.fake.write(100, to: "Work/\(package)/.build")
            FileManager.default.createFile(atPath: "\(work)/\(package)/Package.swift", contents: Data())
        }
        let scan = self.fake.scanModel(projectFolders: work)
        scan.scan()
        await Condition { !scan.isScanTaskRunning && scan.lastScan != nil }.met()
        #expect(scan.rows[.swiftpmBuilds]?.kilobytes == 200)
        #expect(scan.warnings.isEmpty)

        // A repository since the scan, and this Mac's git fails.
        self.fake.write(1, to: "Work/Other/.git")
        let policy = try #require(scan.policy)
        let trip = "\(policy.homeReal)/Work/Trip"
        let aside = "\(self.fake.home.root)/aside"
        let listed = scan.listed(inside: trip)
        let note = "Skipped \(policy.tilde("\(policy.homeReal)/Work/Other/.build")): "
            + "couldn't check whether git tracks it."
        #expect(await scan.change(listed) { _ in self.move(trip, to: aside) })
        let row = try #require(scan.rows[.swiftpmBuilds])
        #expect(!row.isLive && row.kilobytes == 0)
        #expect(scan.warnings == [note])

        scan.scan()
        await Condition { !scan.isScanTaskRunning && !scan.isScanning }.met()
        #expect(scan.rows[.swiftpmBuilds]?.result == row.result, "a scan says the same")
        #expect(scan.warnings == [note])

        #expect(await scan.change(listed) { _ in self.move(aside, to: trip) })
        #expect(scan.rows[.swiftpmBuilds]?.kilobytes == 100)
        #expect(scan.warnings == [note])
    }

    @Test
    func `nothing moves while a clean has the rows, and nothing is measured when nothing moved`() async {
        self.fake.writeFourItems()
        let scan = self.fake.scanModel()
        scan.scan()
        await Condition { !scan.isScanTaskRunning && scan.lastScan != nil }.met()
        let listed = ListedInside(items: [.npmCache])
        var measured: [Item] = []
        scan.onMeasuringAgain = { measured.append($0) }
        var turns = 0
        let changedNothing = await !scan.change(listed) { _ in
            turns += 1
            return false
        }
        #expect(changedNothing && turns == 1)

        #expect(scan.beginCleaning() != nil)
        let waited = await !scan.change(listed) { _ in
            turns += 1
            return true
        }
        #expect(waited && turns == 1, "it had no turn")
        #expect(measured.isEmpty)
    }
}
