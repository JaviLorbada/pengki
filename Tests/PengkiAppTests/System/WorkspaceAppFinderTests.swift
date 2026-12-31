import Foundation
import Testing
@testable import PengkiApp

@Suite("The app that keeps a folder in Library")
struct WorkspaceAppFinderTests {
    private let home = TemporaryHome()

    private var finder: WorkspaceAppFinder {
        WorkspaceAppFinder(applications: ["\(self.home.path)/Applications"])
    }

    @Test
    func `a folder named after an app is that app's`() async {
        let app = "\(self.home.path)/Applications/Lost Valley.app"
        FileManager.default.makeFolder(app)
        let found = await self.finder.app(keeping: "\(self.home.path)/Library/Application Support/Lost Valley")
        #expect(found == KeepingApp(name: "Lost Valley", path: app))
    }

    @Test(arguments: [
        "Kite",
        "com.example.no-such-app",
        "group.com.example.no-such-app",
        "A1B2C3D4E5.com.example.none"
    ])
    func `one no app here keeps has none`(_ folder: String) async {
        #expect(await self.finder.app(keeping: "\(self.home.path)/Library/Containers/\(folder)") == nil)
    }
}
