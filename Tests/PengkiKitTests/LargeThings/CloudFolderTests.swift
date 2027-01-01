import Testing
@testable import PengkiKit

@Suite("Which cloud keeps a file too")
struct CloudFolderTests {
    @Test(arguments: [
        ("/h/Library/CloudStorage/Dropbox/Trip", "Dropbox"), (
            "/h/Library/CloudStorage/OneDrive-Personal/Trip",
            "OneDrive",
        ),
        ("/h/Library/Mobile Documents/com~apple~CloudDocs/Trip", "iCloud"), ("/h/Movies/Trip", nil),
        ("/h/Library/CloudStorage", nil), ("/other/Library/CloudStorage/Dropbox/Trip", nil),
    ])
    func `it goes by the cloud's folder in Library, without the account`(path: String, name: String?) {
        #expect(CloudFolder(of: path, home: "/h").name == name)
    }

    @Test
    func `the question hears of it`() async throws {
        let mac = FakeMac()
        let engine = try mac.engine(includeExtras: false)
        let path = "\(engine.policy.homeReal)/Library/CloudStorage/Dropbox/Trip"
        mac.home.fill(path)
        let told = await engine.check(LargeThing(path: path, kind: .folder, kilobytes: 1))
        #expect(told.contents?.cloud == "Dropbox")
    }
}
