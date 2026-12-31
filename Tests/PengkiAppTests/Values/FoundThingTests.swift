import Testing
@testable import PengkiApp
@testable import PengkiKit

@Suite("A big thing no other screen lists, by name")
struct FoundThingTests {
    private func found(_ path: String, _ kind: LargeThingKind, app: KeepingApp? = nil) -> FoundThing {
        FoundThing(thing: LargeThing(path: path, kind: kind, kilobytes: 5), app: app)
    }

    @Test
    func `a file keeps its ending, and an app or a library goes without it`() {
        #expect(self.found("/h/Movies/Trip.mov", .video).name == "Trip.mov")
        #expect(self.found("/Applications/Lost Valley.app", .app).name == "Lost Valley")
        #expect(self.found("/h/Pictures/Family.photoslibrary", .library).name == "Family")
        #expect(self.found("/h/.hidden", .library).name == ".hidden")
    }

    @Test
    func `what an app keeps goes by the app, or by its folder when none is known`() {
        let path = "/h/Library/Containers/com.apple.podcasts"
        let app = KeepingApp(name: "Podcasts", path: "/System/Applications/Podcasts.app")
        #expect(self.found(path, .appData, app: app).name == "Podcasts")
        #expect(self.found(path, .appData).name == "com.apple.podcasts")
    }
}
