import Testing
@testable import PengkiApp

@Suite("The command line tool's words")
struct ToolLinkStatusTests {
    @Test
    func `a pengki that isn't this app's is named and left alone`() {
        #expect(ToolLinkStatus.taken(destination: "/opt/pengki").note == """
        ~/.local/bin/pengki is already there, a link to /opt/pengki, so Pengki leaves it alone. To use the tool \
        in this app, move that one away first.
        """)
        #expect(ToolLinkStatus.taken(destination: nil).note.contains("already there, and isn't a link to this app, so"))
    }

    @Test(arguments: [ToolLinkStatus.noTool, .appNotInPlace, .linked, .taken(destination: nil)])
    func `only a free name can be installed`(status: ToolLinkStatus) {
        #expect(ToolLinkStatus.notLinked.canInstall)
        #expect(!status.canInstall)
    }
}
