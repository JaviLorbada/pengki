import Foundation
import Testing
@testable import PengkiKit

/// When each folder last changed: the newest modification time of anything
/// in it, kept while measuring.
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
}
