import Foundation
import Testing
@testable import PengkiKit

/// What stays in a custom DerivedData location even when it is picked by
/// itself, wherever that location points.
@Suite("Folders Pengki never cleans")
struct ProtectedFoldersTests {
    private let mac = FakeMac()
    private var home: FakeHome {
        self.mac.home
    }

    /// Scans with `location`, inside the fake home, as Xcode's, and tries to
    /// clean the folder of that `name` in it.
    private func cleaned(
        _ name: String,
        in location: String,
    ) async throws -> (listed: UnrecognizedFolder, outcome: CleanOutcome) {
        self.mac.tools.customDerivedData = self.home.path(location)
        let engine = try self.mac.engine(includeExtras: false)
        let result = try #require(await engine.scan().collected().result(.derivedData))
        let folder = try #require(result.unrecognized?.first { FileSystem.basename($0.path) == name })
        #expect(!result.paths.contains(folder.path))
        let told = FolderCheck(repository: .notFound, id: FileID(folder.path))
        return await (folder, engine.clean(folder, of: result, told: told))
    }

    @Test(arguments: [
        ("Library/Developer/Xcode", "Archives"),
        ("Library/Developer/Xcode", "UserData"),
        ("Library/Developer/Xcode", "Products"),
        ("Library/Developer/Xcode", "iOS DeviceSupport"),
        ("Library/Developer", "CoreSimulator"),
        ("Library/MobileDevice", "Provisioning Profiles"),
        ("Library/Android", "sdk"),
        ("Library", "Developer"),
        ("Library/Developer/Mine", "Notes"),
        (".android", "avd"),
        (".codex", "sessions"),
        ("Library", "\u{301}Notes"),
        (".codex", "\u{301}notes"),
    ])
    func `nothing in the Library, or in a hidden folder of the home folder, goes`(
        location: String,
        name: String,
    ) async throws {
        self.home.fill(self.home.path("\(location)/\(name)/Inside"))
        let (listed, outcome) = try await self.cleaned(name, in: location)
        #expect(listed.protection == .system)
        #expect(outcome.removed.isEmpty)
        #expect(outcome.warnings.contains { $0.utf8.contains(name.utf8) })
        #expect(self.home.isDirectory(self.home.path("\(location)/\(name)/Inside")))
    }

    @Test
    func `a link to the Library is the Library`() async throws {
        self.home.fill(self.home.path("Library/Developer/Xcode/Archives/2026-12-25"))
        self.home.symlink(self.home.path("Library/Developer"), at: self.home.path("Builds"))
        let (listed, outcome) = try await self.cleaned("Archives", in: "Builds/Xcode")
        #expect(listed.protection == .system)
        #expect(outcome.removed.isEmpty)
    }

    @Test(arguments: ["", "/", "..", "/Volumes"])
    func `the home folder, a volume and anything above list nothing to clean`(location: String) async throws {
        self.home.fill(self.home.path("Documents/Notes"))
        self.mac.tools.customDerivedData = location.hasPrefix("/") ? location : self.home.path(location)
        let result = try #require(
            await self.mac.engine(includeExtras: false).scan().collected().result(.derivedData),
        )
        #expect(result.unrecognized?.isEmpty ?? true)
        #expect(result.paths.isEmpty)
    }

    @Test(arguments: [
        ("Archives", "2026-12-25/App.xcarchive", FolderProtection.archives),
        ("App.xcarchive", "dSYMs", .archives),
        ("Apps", "Xcode-27.app/Contents", .tools),
        ("Xcode.app", "Contents", .tools),
        ("Tool.app", "Contents", .tools),
        ("Apps", "Android Studio.app/Contents", .tools),
        ("sdk", "platform-tools", .tools),
        ("sdk", "cmdline-tools", .tools),
        ("sdk", "system-images", .tools),
        ("Emulators", "Pixel_8.avd", .tools),
    ])
    func `Xcode Archives, Xcodes and Android's tools stay outside the Library too`(
        name: String,
        inside: String,
        protection: FolderProtection,
    ) async throws {
        self.home.fill(self.home.path("Developer/\(name)/\(inside)"))
        let (listed, outcome) = try await self.cleaned(name, in: "Developer")
        #expect(listed.protection == protection)
        #expect(outcome.removed.isEmpty)
        #expect(!outcome.warnings.isEmpty)
        #expect(self.home.isDirectory(self.home.path("Developer/\(name)/\(inside)")))
    }

    @Test(arguments: [
        ("Backups/App.xcarchive", "dSYMs", FolderProtection.archives),
        ("Backups/App.xcarchive/Products", "Applications", .archives),
        ("Apps/Xcode-27.app/Contents", "Developer", .tools),
        ("Apps/Tool.app/Contents", "Resources", .tools),
        ("Emulators/Pixel_8.avd", "snapshots", .tools),
        ("sdk", "platforms", .tools),
        ("sdk/platforms", "android-37", .tools),
        ("new-sdk", "cmdline-tools", .tools),
        ("new-sdk", "licenses", .tools),
    ])
    func `what is inside an archive, an app or Android's SDK stays too`(
        location: String,
        name: String,
        protection: FolderProtection,
    ) async throws {
        self.home.mkdir(self.home.path("sdk/platform-tools"))
        self.home.mkdir(self.home.path("new-sdk/platform-tools"))
        self.home.mkdir(self.home.path("new-sdk/cmdline-tools"))
        self.home.fill(self.home.path("\(location)/\(name)"))
        let (listed, outcome) = try await self.cleaned(name, in: location)
        #expect(listed.protection == protection)
        #expect(outcome.removed.isEmpty)
        #expect(self.home.isDirectory(self.home.path("\(location)/\(name)")))
    }

    /// Something never cleaned could be in the part it can't read.
    @Test(arguments: [("Work", FolderProtection.unreadable), ("Work/a/b/c", nil)])
    func `a folder it can't look all through stays`(closed: String, protection: FolderProtection?) async throws {
        let folder = self.home.path("Developer/\(closed)/Closed")
        self.home.fill("\(folder)/App.xcarchive")
        try FileManager.default.setAttributes([.posixPermissions: 0], ofItemAtPath: folder)
        defer {
            try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: folder)
        }

        let (listed, outcome) = try await self.cleaned("Work", in: "Developer")
        #expect(listed.protection == protection)
        #expect(outcome.removed.isEmpty)
        #expect(outcome.warnings.contains { $0.contains("couldn't look all through it") })
    }

    /// Only a case-sensitive disk holds both; on any other they are one.
    @Test
    func `one part under two spellings is still one part`() async throws {
        self.home.mkdir(self.home.path("Developer/Atlas/platforms/ios"))
        self.home.mkdir(self.home.path("Developer/Atlas/Platforms/ios"))
        let (listed, outcome) = try await self.cleaned("Atlas", in: "Developer")
        #expect(outcome.removed.map(\.original) == [listed.path])
    }

    @Test(arguments: ["emulator", "ndk"])
    func `an SDK with little more than an emulator or an NDK is one too`(part: String) async throws {
        self.home.fill(self.home.path("Developer/sdk/\(part)/Inside"))
        self.home.fill(self.home.path("Developer/sdk/platforms/android-37"))
        let (listed, outcome) = try await self.cleaned("sdk", in: "Developer")
        #expect(listed.protection == .tools)
        #expect(outcome.removed.isEmpty)
    }

    /// Someone short of space can keep a part on another disk, there or not.
    @Test(arguments: [("Work", "Work/a/b/sdk", true), ("Work", "Work/a/b/sdk", false), ("platforms", "", false)])
    func `an SDK is known by a part that links to another disk too`(
        name: String,
        sdk: String,
        isThere: Bool,
    ) async throws {
        let sdk = self.home.path("Developer/\(sdk)")
        let disk = self.home.path("Disk/build-tools")
        if isThere {
            self.home.fill("\(disk)/37.0.0")
        }
        self.home.fill("\(sdk)/platforms/android-37")
        self.home.symlink(disk, at: "\(sdk)/build-tools")
        let (_, outcome) = try await self.cleaned(name, in: "Developer")
        #expect(outcome.removed.isEmpty)
        #expect(outcome.warnings.contains { $0.contains("Android") })
        #expect(self.home.isDirectory("\(sdk)/platforms/android-37"))
    }

    /// Around a folder it only matters on a case-sensitive disk; any other
    /// finds the part by either name.
    @Test(arguments: [("Work", "Work/a/b/sdk"), ("Platforms", "")])
    func `an SDK is known whatever the letter case of its parts`(name: String, sdk: String) async throws {
        self.home.fill(self.home.path("Developer/\(sdk)/Build-Tools/37.0.0"))
        self.home.fill(self.home.path("Developer/\(sdk)/Platforms/android-37"))
        let (_, outcome) = try await self.cleaned(name, in: "Developer")
        #expect(outcome.removed.isEmpty)
        #expect(outcome.warnings.contains { $0.contains("Android") })
    }

    @Test(arguments: [("android", FolderProtection.tools), ("Work", nil)])
    func `an SDK is known by any two of its parts, however deep`(name: String, listed: FolderProtection?) async throws {
        let sdk = self.home.path("Developer/\(name == "Work" ? "Work/a/b/sdk" : name)")
        self.home.fill("\(sdk)/build-tools/37.0.0")
        self.home.fill("\(sdk)/platforms/android-37")
        let (folder, outcome) = try await self.cleaned(name, in: "Developer")
        #expect(folder.protection == listed)
        #expect(outcome.removed.isEmpty)
        #expect(outcome.warnings.contains { $0.contains("Android") })
        #expect(self.home.isDirectory("\(sdk)/platforms/android-37"))
    }

    @Test
    func `an archive deeper than the scan looks is found right before the clean`() async throws {
        let archive = self.home.path("Developer/Work/client/build/output/App.xcarchive")
        self.home.fill(archive)
        let (listed, outcome) = try await self.cleaned("Work", in: "Developer")
        #expect(listed.protection == nil)
        #expect(outcome.removed.isEmpty)
        #expect(outcome.warnings.contains { $0.contains("client/build/output/App.xcarchive") })
        #expect(self.home.isDirectory(archive))
    }

    @Test(arguments: [("Sources", FolderProtection.tracked), ("Notes", nil)])
    func `a folder that a repository above tracks stays`(name: String, protection: FolderProtection?) async throws {
        self.home.fill(self.home.path("App/Sources"))
        self.home.fill(self.home.path("App/Notes"))
        self.home.git(["-C", self.home.path("App"), "init", "-q"])
        self.home.git(["-C", self.home.path("App"), "add", "Sources"])
        let (listed, outcome) = try await self.cleaned(name, in: "App")
        #expect(listed.protection == protection)
        #expect(outcome.removed.isEmpty == (protection != nil))
    }

    @Test
    func `a project of your own, with an app it built, can go`() async throws {
        self.home.mkdir(self.home.path("Developer/platform-tools"))
        self.home.mkdir(self.home.path("Developer/Atlas/platforms/ios"))
        self.home.mkdir(self.home.path("Developer/Atlas/licenses"))
        self.home.fill(self.home.path("Developer/Atlas/build/Release/Atlas.app/Contents"))
        let (listed, outcome) = try await self.cleaned("Atlas", in: "Developer")
        #expect(listed.protection == nil)
        #expect(outcome.removed.map(\.original) == [listed.path])
    }
}
