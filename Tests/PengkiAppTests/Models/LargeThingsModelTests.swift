import Testing
@testable import PengkiApp
@testable import PengkiKit

@MainActor
@Suite("What else is big on the Mac")
struct LargeThingsModelTests {
    private let mac = FakeWholeMac()
    private let trip = LargeThing(path: "/h/Movies/Trip.mov", kind: .video, kilobytes: 9000)
    private let old = LargeThing(path: "/h/Documents/Old", kind: .folder, kilobytes: 7000)

    private func model(apps: [String: KeepingApp] = [:]) -> LargeThingsModel {
        LargeThingsModel(source: FakeWholeMacGiver(self.mac), apps: FakeAppFinder(apps: apps))
    }

    @Test
    func `a look leaves out what is listed, and gives what it found and where it couldn't look`() async {
        let podcasts = LargeThing(path: "/h/Library/Containers/com.apple.podcasts", kind: .appData, kilobytes: 5000)
        let app = KeepingApp(name: "Podcasts", path: "/System/Applications/Podcasts.app")
        let missed = [MissedFolder(path: "/h/Desktop", reason: .wouldAsk)]
        let model = self.model(apps: [podcasts.path: app, self.old.path: app])
        #expect(model.look == .due)
        model.look(besides: ["/listed"])
        #expect(model.look == .looking)
        await Condition { self.mac.looks == [["/listed"]] }.met()

        self.mac.end(LargeThings(things: [self.trip, self.old, podcasts], missed: missed))
        await Condition { model.look == .ended }.met()
        #expect(model.found.map(\.name) == ["Trip.mov", "Old", "Podcasts"], "only an app's data goes by its app")
        #expect(model.missed == missed)
    }

    @Test
    func `there is one look after each scan, however often it is asked for`() async {
        let model = self.model()
        model.look(besides: [])
        model.look(besides: ["/again"])
        await Condition { self.mac.looks.count == 1 }.met()
        self.mac.end(LargeThings(things: [], missed: []))
        await Condition { model.look == .ended }.met()
        model.look(besides: ["/again"])
        #expect(model.look == .ended)
        #expect(self.mac.looks == [[]])
    }

    @Test
    func `a scan starting makes the next look due, and the last one's things stay until that ends`() async {
        let model = self.model()
        model.look(besides: [])
        await Condition { self.mac.looks.count == 1 }.met()
        self.mac.end(LargeThings(things: [self.trip], missed: []))
        await Condition { model.look == .ended }.met()

        model.scanStarted()
        #expect(model.look == .due)
        model.look(besides: [])
        await Condition { self.mac.looks.count == 2 }.met()
        #expect(model.found.map(\.thing) == [self.trip])
        self.mac.end(look: 1, LargeThings(things: [self.old], missed: []))
        await Condition { model.look == .ended }.met()
        #expect(model.found.map(\.thing) == [self.old])
    }

    @Test(arguments: [true, false])
    func `a look that a scan replaced changes nothing, whether it stopped or ended`(_ stopped: Bool) async {
        let model = self.model()
        model.look(besides: [])
        await Condition { self.mac.looks.count == 1 }.met()
        model.scanStarted()
        model.look(besides: [])
        await Condition { self.mac.looks.count == 2 }.met()
        self.mac.end(look: 0, stopped ? nil : LargeThings(things: [self.trip], missed: []))
        self.mac.end(look: 1, LargeThings(things: [self.old], missed: []))
        await Condition { model.look == .ended }.met()
        #expect(model.found.map(\.thing) == [self.old])
    }

    @Test
    func `without a home folder to scan nothing looks, and nothing says a look ended`() {
        let model = LargeThingsModel(source: FakeWholeMacGiver(nil), apps: FakeAppFinder())
        model.look(besides: [])
        #expect(model.look == .due)
        #expect(model.found.isEmpty)
    }
}
