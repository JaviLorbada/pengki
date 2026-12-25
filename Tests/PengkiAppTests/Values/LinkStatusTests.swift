import Testing
@testable import PengkiApp

@Suite("The command line tool's words")
struct LinkStatusTests {
    @Test
    func `a pengki that isn't this app's is named and left alone`() {
        #expect(LinkStatus.taken(destination: "/opt/pengki").note(for: .tool) == """
        ~/.local/bin/pengki is already there, a link to /opt/pengki, so Pengki leaves it alone. To use the tool \
        in this app, move that one away first.
        """)
        let file = LinkStatus.taken(destination: nil).note(for: .tool)
        #expect(file.contains("already there, and isn't a link to this app, so"))
    }

    @Test(arguments: [LinkStatus.notInApp, .appNotInPlace, .linked, .taken(destination: nil)])
    func `only a free name can be installed`(status: LinkStatus) {
        #expect(LinkStatus.notLinked.canInstall)
        #expect(!status.canInstall)
    }
}
