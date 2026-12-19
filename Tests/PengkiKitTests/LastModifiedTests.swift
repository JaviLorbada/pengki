import Foundation
import Testing
@testable import PengkiKit

/// When each folder last changed: the newest modification time of anything
/// in it, kept while measuring, per folder where the parts are listed.
@Suite("When folders last changed")
struct LastModifiedTests {
    private let earlier = Date(timeIntervalSince1970: 1_790_000_000)
    private let later = Date(timeIntervalSince1970: 1_793_000_000)

    @Test
    func `a folder last changed when anything in it did, its folders included`() {
        let home = FakeHome()
        let tree = home.path("tree")
        home.write("\(tree)/README", "x")
        home.write("\(tree)/lib/package/index.js", "x")
        let longAgo = Date(timeIntervalSince1970: 499_162_500)
        home.setModified("\(tree)/README", self.earlier)
        // npm gives every installed file the same date long ago; the folders
        // it installs into change as it works.
        home.setModified("\(tree)/lib/package/index.js", longAgo)
        home.setModified("\(tree)/lib/package", longAgo)
        home.setModified("\(tree)/lib", self.later)
        home.setModified(tree, self.earlier)

        #expect(SizeMeasurer().measure(tree).lastModified == self.later)
        #expect(SizeMeasurer().measure(home.path("missing")).lastModified == nil)
    }

    @Test
    func `the date is in whole seconds, as a saved scan keeps it`() throws {
        let home = FakeHome()
        let tree = home.fill(home.path("tree"))

        let date = try #require(SizeMeasurer().measure(tree).lastModified)
        #expect(date.timeIntervalSince1970 == date.timeIntervalSince1970.rounded(.down))
    }

    @Test
    func `each build folder keeps when it last changed, and the item the newest`() async throws {
        let mac = FakeMac()
        let home = mac.home
        for project in ["Atlas", "Fieldwork"] {
            home.touch("\(home.projects)/\(project)/Package.swift")
            home.fill("\(home.projects)/\(project)/.build/debug")
        }
        home.setModifiedThroughout("\(home.projects)/Atlas/.build", self.earlier)
        home.setModifiedThroughout("\(home.projects)/Fieldwork/.build", self.later)

        let engine = try mac.engine()
        let result = try #require(await engine.scan().collected().result(.swiftpmBuilds))
        let projects = "\(engine.policy.homeReal)/Workspace"
        #expect(result.folderLastModified == [
            "\(projects)/Atlas/.build": self.earlier,
            "\(projects)/Fieldwork/.build": self.later,
        ])
        #expect(result.lastModified == self.later)
    }

    @Test
    func `each DerivedData project keeps when it last changed, and the item the newest entry`() async throws {
        let mac = FakeMac()
        let home = mac.home
        let folder = home.path(FakeHome.derivedData)
        home.makeDerivedData(
            "\(folder)/Atlas-abc",
            workspace: home.path("Workspace/Atlas/Atlas.xcodeproj"),
            lastAccessed: nil,
        )
        home.fill("\(folder)/ModuleCache.noindex")
        home.setModifiedThroughout("\(folder)/Atlas-abc", self.earlier)
        home.setModifiedThroughout("\(folder)/ModuleCache.noindex", self.later)

        let engine = try mac.engine()
        let result = try #require(await engine.scan().collected().result(.derivedData))
        #expect(result.derivedData?.projects.map(\.lastModified) == [self.earlier])
        #expect(result.lastModified == self.later)
    }

    @Test
    func `cleaning the newest folder dates the item by the others, and Put Back brings its date back`() {
        let atlas = "/w/Atlas/.build"
        let fieldwork = "/w/Fieldwork/.build"
        let result = ItemResult(
            item: .swiftpmBuilds,
            paths: [atlas, fieldwork],
            kilobytes: 30,
            location: "",
            folderKilobytes: [atlas: 10, fieldwork: 20],
            lastModified: self.later,
            folderLastModified: [atlas: self.earlier, fieldwork: self.later],
        )

        let left = result.removing([.folder(fieldwork)])
        #expect(left.lastModified == self.earlier)
        #expect(left.folderLastModified == [atlas: self.earlier])
        #expect(left.restoring([.folder(fieldwork)], from: result) == result)
    }

    @Test
    func `a scan saved before dates were kept comes back without them`() throws {
        let result = try JSONDecoder().decode(ItemResult.self, from: Data(#"""
        {"item": "swiftpm-builds", "paths": ["/w/A/.build"], "kilobytes": 4, "location": "",
         "sizeKnown": true, "folderKilobytes": {"/w/A/.build": 4}}
        """#.utf8))
        #expect(result.lastModified == nil)
        #expect(result.folderLastModified == nil)

        let project = try JSONDecoder().decode(DerivedDataProject.self, from: Data(#"""
        {"name": "A/A", "status": {"gone": {}}, "kilobytes": 5, "folder": "/dd/A", "workspacePath": "/w/A"}
        """#.utf8))
        #expect(project.lastModified == nil)
    }
}
