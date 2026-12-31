import Testing
@testable import PengkiKit

@Suite("A custom DerivedData location with other things in it")
struct CustomDerivedDataTests {
    private let mac = FakeMac()
    private var home: FakeHome {
        self.mac.home
    }

    /// `Developer`, chosen as Xcode's location: two projects' build folders
    /// and two shared caches beside a project's source.
    init() {
        self.mac.tools.customDerivedData = self.home.path("Developer")
        for name in ["App", "Atlas"] {
            self.home.makeDerivedData(
                self.home.path("Developer/\(name)-abc"),
                workspace: self.home.path("Workspace/\(name)/\(name).xcodeproj"),
                lastAccessed: nil,
            )
        }
        self.home.fill(self.home.path("Developer/ModuleCache.noindex"))
        self.home.fill(self.home.path("Developer/SymbolCache.noindex"))
        self.home.mkdir(self.home.path("Developer/MyApp/.git"))
        self.home.write(self.home.path("Developer/MyApp/main.swift"), "print()\n")
    }

    private func scanned() async throws -> (Engine, ItemResult) {
        let engine = try self.mac.engine(includeExtras: false)
        return try (engine, #require(await engine.scan().collected().result(.derivedData)))
    }

    private func left() -> [String] {
        FileSystem.childNames(self.home.path("Developer")).sortedBytewise()
    }

    @Test
    func `a clean takes what Xcode made and leaves the source, and says so`() async {
        let run = await self.mac.pengki(["--run", "--yes"])
        #expect(run.status == 0)
        #expect(self.left() == ["MyApp"])
        #expect(self.home.isFile(self.home.path("Developer/MyApp/main.swift")))
        #expect(run.standardError.contains("Skipped everything else in ~/Developer"))
    }

    @Test
    func `folders Xcode didn't make are listed apart, and a clean leaves them listed`() async throws {
        let developer = self.home.path("Developer")
        self.home.fill("\(developer)/Notes")
        self.home.fill("\(developer)/.hidden")
        self.home.touch("\(developer)/loose.txt")
        self.home.symlink("\(developer)/MyApp", at: "\(developer)/Linked")

        let (engine, result) = try await self.scanned()
        let real = "\(engine.policy.homeReal)/Developer"
        let expected = [
            UnrecognizedFolder(path: "\(real)/MyApp", isRepository: true),
            UnrecognizedFolder(path: "\(real)/Notes", isRepository: false),
        ]
        #expect(result.unrecognized == expected)
        #expect(!result.paths.contains { path in expected.contains { $0.path == path } })

        let outcome = await engine.clean([.other, .folder(expected[0].path)], of: result, mode: .delete)
        #expect(result.removing(outcome.cleaned).unrecognized == expected)
        _ = await engine.clean(result, mode: .delete)
        #expect(self.left() == [".hidden", "Linked", "MyApp", "Notes", "loose.txt"])
    }

    @Test
    func `the report and the JSON count only what a clean would free`() async throws {
        self.home.writeZeros(self.home.path("Developer/MyApp/blob"), kilobytes: 4096)
        let (engine, result) = try await self.scanned()
        let developer = "\(engine.policy.homeReal)/Developer"
        #expect(result.paths == ["App-abc", "Atlas-abc", "ModuleCache.noindex", "SymbolCache.noindex"]
            .map { "\(developer)/\($0)" })
        #expect(result.kilobytes > 0 && result.kilobytes < 4096)
        #expect(result.derivedData?.totalKilobytes == result.kilobytes)
        #expect(result.folderKilobytes?.values.reduce(0, +) == result.kilobytes)

        let json = await self.mac.pengki(["--json"]).output
        #expect(json.contains("\(developer)/App-abc\""))
        #expect(json.contains("Skipped everything else in ~/Developer"))
        #expect(!json.contains("MyApp"))
    }

    @Test(arguments: [
        (ItemPart.moduleCache, "ModuleCache.noindex"),
        (.other, "SymbolCache.noindex"),
        (.compilationCache, ""),
    ])
    func `a shared part takes only its own folder, and Put Back returns it`(part: ItemPart, name: String) async throws {
        let (engine, result) = try await self.scanned()
        let before = self.left()

        let outcome = await engine.clean([part], of: result, mode: .trash)
        #expect(self.left() == before.filter { $0 != name })
        let left = result.removing(outcome.cleaned)
        #expect(left.paths == result.paths.filter { FileSystem.basename($0) != name })
        #expect(left.derivedData?.totalKilobytes == left.kilobytes)

        let putBack = await engine.putBack(outcome.outcome)
        #expect(self.left() == before)
        #expect(left.restoring(outcome.restored(by: putBack), from: result) == result)
    }

    @Test
    func `one project goes on its own, and a folder that isn't Xcode's never does`() async throws {
        let (engine, result) = try await self.scanned()
        let app = try #require(result.paths.first)
        let source = "\(FileSystem.dirname(app))/MyApp"

        let outcome = await engine.clean([.folder(app), .folder(source)], of: result, mode: .delete)
        #expect(outcome.cleaned == [.folder(app)])
        #expect(self.left() == ["Atlas-abc", "ModuleCache.noindex", "MyApp", "SymbolCache.noindex"])
        #expect(result.removing(outcome.cleaned).paths == Array(result.paths.dropFirst()))
    }

    @Test
    func `source Xcode built into, a repository, a link and an unknown name all stay`() async {
        let developer = self.home.path("Developer")
        self.home.makeDerivedData("\(developer)/Here", workspace: "\(developer)/Here/Here.xcodeproj", lastAccessed: nil)
        self.home.makeDerivedData("\(developer)/Package", workspace: "\(developer)/Package", lastAccessed: nil)
        self.home.makeDerivedData("\(developer)/Clone", workspace: "/gone/Clone.xcodeproj", lastAccessed: nil)
        self.home.touch("\(developer)/Clone/.git")
        self.home.symlink("\(developer)/App-abc", at: "\(developer)/Linked")
        self.home.fill("\(developer)/Logs.noindex")

        let run = await self.mac.pengki(["--run", "--yes"])
        #expect(run.status == 0)
        #expect(self.left() == ["Clone", "Here", "Linked", "Logs.noindex", "MyApp", "Package"])
    }

    @Test(arguments: [true, false])
    func `a repository with a name of Xcode's stays, bare or with its disk missing`(isBare: Bool) async throws {
        let folder = self.home.path("Developer/App-abcdefghijklmnopqrstuvwxyzab")
        self.home.makeDerivedData(folder, workspace: "/gone/App.xcodeproj", lastAccessed: nil)
        if isBare {
            self.home.git(["init", "-q", "--bare", folder])
        } else {
            self.home.symlink("/Volumes/Gone/App.git", at: "\(folder)/.git")
        }
        let (engine, result) = try await self.scanned()
        #expect(result.unrecognized?.contains { $0.path.hasSuffix("zab") && $0.isRepository } == true)
        _ = await engine.clean(result, mode: .delete)
        #expect(self.home.isDirectory(folder))
    }

    @Test
    func `a project built into its own folder stays once that is renamed or copied`() async throws {
        let developer = self.home.path("Developer")
        self.home.mkdir("\(developer)/Here/Here.xcodeproj")
        for (name, workspace) in [("Renamed", "Old/Old.xcodeproj"), ("Here copy", "Here/Here.xcodeproj")] {
            self.home.makeDerivedData("\(developer)/\(name)", workspace: "\(developer)/\(workspace)", lastAccessed: nil)
            self.home.write("\(developer)/\(name)/main.swift", "print()\n")
        }
        // Given to `xcodebuild -derivedDataPath`: no name of Xcode's, and nothing of anyone else's.
        self.home.makeDerivedData("\(developer)/CI", workspace: "/gone/App.xcodeproj", lastAccessed: nil)
        self.home.fill("\(developer)/CI/ModuleCache.noindex")
        // Xcode's own name for it says enough.
        let named = "App-abcdefghijklmnopqrstuvwxyzab"
        self.home.makeDerivedData("\(developer)/\(named)", workspace: "/gone/App.xcodeproj", lastAccessed: nil)
        self.home.fill("\(developer)/\(named)/New.noindex")

        let (_, result) = try await self.scanned()
        #expect(result.unrecognized?.map { FileSystem.basename($0.path) } == ["Here", "Here copy", "MyApp", "Renamed"])

        let run = await self.mac.pengki(["--run", "--yes"])
        #expect(run.status == 0)
        #expect(self.left() == ["Here", "Here copy", "MyApp", "Renamed"])
        #expect(self.home.isFile("\(developer)/Renamed/main.swift"))
    }

    @Test
    func `a build folder without an info.plist goes, by its name and what it holds`() async throws {
        let developer = self.home.path("Developer")
        let hash = "abcdefghijklmnopqrstuvwxyzab"
        self.home.fill("\(developer)/Listed-\(hash)/Logs/Package")
        self.home.fill("\(developer)/Two-Words-\(hash)/Logs/Build")
        self.home.fill("\(developer)/Two-Words-\(hash)/SourcePackages/checkouts")
        self.home.touch("\(developer)/Two-Words-\(hash)/.DS_Store")
        // Someone's own file beside Xcode's, nothing at all, and other names.
        self.home.fill("\(developer)/Mine-\(hash)/Logs")
        self.home.touch("\(developer)/Mine-\(hash)/notes.md")
        self.home.touch("\(developer)/Empty-\(hash)/.DS_Store")
        // Xcode keeps its shared caches beside a project's folder, not in it.
        self.home.fill("\(developer)/Caches-\(hash)/Logs")
        self.home.fill("\(developer)/Caches-\(hash)/ModuleCache.noindex")
        let others = [
            "Short-\(hash.dropLast())",
            "Long-\(hash)c",
            "Upper-\(hash.uppercased())",
            "Plain\(hash)",
            "-\(hash)",
        ]
        for name in others {
            self.home.fill("\(developer)/\(name)/Logs")
        }

        let (_, result) = try await self.scanned()
        #expect(result.folders(of: .other).map(FileSystem.basename)
            == ["Listed-\(hash)", "SymbolCache.noindex", "Two-Words-\(hash)"])
        #expect(result.derivedData?.totalKilobytes == result.kilobytes)

        let run = await self.mac.pengki(["--run", "--yes"])
        #expect(run.status == 0)
        #expect(self.left() == (others + ["Caches-\(hash)", "Empty-\(hash)", "Mine-\(hash)", "MyApp"]).sortedBytewise())
    }

    /// What is left unread may be someone's own.
    @Test
    func `a build folder whose names can't all be read stays`() async throws {
        let folder = FileSystem.resolved(self.home.path("Developer")) + "/Mine-abcdefghijklmnopqrstuvwxyzab"
        self.home.fill("\(folder)/Logs")
        for (files, isMade) in [(FlakyFileSystem(), true), (FlakyFileSystem(cutShort: [folder: ["Logs"]]), false)] {
            let engine = try self.mac.engine(includeExtras: false, files: files)
            let result = try #require(await engine.scan().collected().result(.derivedData))
            #expect(result.folders(of: .other).contains(folder) == isMade)
        }
    }

    @Test(arguments: ["", "/"])
    func `a setting that names the default folder cleans it whole`(suffix: String) async throws {
        let folder = self.home.path(FakeHome.derivedData)
        self.home.fill("\(folder)/Loose")
        self.mac.tools.customDerivedData = folder + suffix
        #expect(try await self.scanned().1.unrecognized == nil)

        let run = await self.mac.pengki(["--run", "--yes"])
        #expect(!self.home.exists(folder))
        #expect(!run.standardError.contains("Skipped everything else"))
    }

    @Test
    func `devclean removes the whole folder, as the script does`() async {
        let run = await self.mac.devclean("--run", "--yes")
        #expect(run.standardError.isEmpty)
        #expect(!self.home.exists(self.home.path("Developer")))
    }
}
