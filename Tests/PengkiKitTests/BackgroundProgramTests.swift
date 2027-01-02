import Foundation
import Testing
@testable import PengkiKit

@Suite("A program macOS runs on its own")
struct BackgroundProgramTests {
    private let home = FakeHome()

    /// An app of macOS's own in the fake home, and its program.
    private func app(_ name: String, hasWindow: Bool) throws -> String {
        try self.app(name, flags: ["LSUIElement": !hasWindow])
    }

    private func app(_ name: String, flags: [String: Any]) throws -> String {
        let contents = self.home.path("Applications/\(name).app/Contents")
        self.home.mkdir(contents)
        try PropertyListSerialization.data(fromPropertyList: flags, format: .xml, options: 0)
            .write(to: URL(filePath: "\(contents)/Info.plist"))
        return "\(contents)/MacOS/\(FileSystem.basename(name))"
    }

    @Test
    func `an app someone can quit isn't one, and one without a window or an extension is`() throws {
        let program = BackgroundProgram(applications: [self.home.path("Applications")])
        let photos = try self.app("Photos", hasWindow: true)
        #expect(!program.matches(photos))
        #expect(try program.matches(self.app("Assistant", hasWindow: false)))
        #expect(program.matches(photos.replacing("MacOS/Photos", with: "Extensions/Share.appex/Contents/MacOS/Share")))
    }

    @Test
    func `an app is one when it says so in either way, as a yes or as text`() throws {
        let program = BackgroundProgram(applications: [self.home.path("Applications")])
        #expect(try program.matches(self.app("Time Machine", flags: ["LSUIElement": "1"])))
        #expect(try program.matches(self.app("Dock Extra", flags: ["LSUIElement": "YES"])))
        #expect(try program.matches(self.app("Agent", flags: ["LSBackgroundOnly": true])))
        #expect(try !program.matches(self.app("Helper", flags: ["LSBackgroundOnly": "0"])))
        #expect(try !program.matches(self.app("Installer", flags: [:])))
    }

    @Test
    func `an app inside another speaks for itself`() throws {
        let program = BackgroundProgram(applications: [self.home.path("Applications")])
        #expect(try !program.matches(self.app("Weather", hasWindow: true)))
        #expect(try program.matches(self.app("Weather.app/Contents/Library/WeatherMenu", hasWindow: false)))
    }

    @Test
    func `macOS's helpers are, and another maker's app isn't, whatever it says`() throws {
        #expect(BackgroundProgram().matches("/usr/libexec/photolibraryd"))
        #expect(BackgroundProgram().matches("/System/Library/CoreServices/launchservicesd"))
        #expect(BackgroundProgram().matches("/System/Library/CoreServices/Finder.app/Contents/MacOS/Finder"))
        #expect(try !BackgroundProgram().matches(self.app("Sync", hasWindow: false)))
    }

    @Test(arguments: ["Applications/Archive Utility", "Installer"])
    func `an app with a window that macOS keeps among its services isn't one`(_ app: String) {
        let program = "/System/Library/CoreServices/\(app).app/Contents/MacOS/\(FileSystem.basename(app))"
        #expect(!BackgroundProgram().matches(program))
    }

    @Test(arguments: ["Cryptexes", "Volumes/Preboot/Cryptexes", "Volumes/Preboot/Cryptexes/Incoming"])
    func `Safari's and WebKit's helpers are, wherever macOS keeps them, and Safari isn't`(_ place: String) {
        let helpers = [
            "OS/System/Library/Frameworks/WebKit.framework/Versions/A/XPCServices/GPU.xpc/Contents/MacOS/GPU",
            "App/usr/libexec/com.apple.Safari.History",
        ]
        #expect(helpers.allSatisfy { BackgroundProgram().matches("/System/\(place)/\($0)") })
        let safari = "App/System/Applications/Safari.app/Contents/MacOS/Safari"
        #expect(!BackgroundProgram().matches("/System/\(place)/\(safari)"))
    }
}
