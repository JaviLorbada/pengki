import Testing
@testable import PengkiKit

/// A bare repository has no `.git`, and may hold branches that are nowhere else.
@Suite("Build folders holding a bare repository")
struct BareRepositoryTests {
    @Test(arguments: RepositorySearchTests.kinds)
    func `a build folder with one stays, also when it came after the scan`(
        _ kind: (item: Item, folder: String, file: String),
    ) async throws {
        let mac = FakeMac()
        let home = mac.home
        let projects = home.projects
        for project in ["Backup", "Later"] {
            home.touch("\(projects)/\(project)/\(kind.file)")
            home.fill("\(projects)/\(project)/\(kind.folder)")
        }
        home.makeBareRepository("\(projects)/Backup/\(kind.folder)/api.git")

        let engine = try mac.engine(includeExtras: false)
        let result = try #require(await engine.scan().collected().result(kind.item))
        #expect(result.kept?.map(\.repositoryInside) == ["api.git"])
        #expect(result.paths == ["\(engine.policy.homeReal)/Workspace/Later/\(kind.folder)"])

        home.makeBareRepository("\(projects)/Later/\(kind.folder)/api.git")
        _ = await engine.clean(result, mode: .delete)
        #expect(home.isFile("\(projects)/Later/\(kind.folder)/api.git/HEAD"))
    }
}
