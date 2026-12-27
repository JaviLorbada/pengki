import Testing
@testable import PengkiApp

@Suite("The words for a link to the tool or the skill")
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

    @Test
    func `a coding agent's row names its own link and the skill`() {
        #expect(LinkStatus.linked.note(for: .skill(for: .codex)) == """
        ~/.agents/skills/pengki is a link to the skill inside this app, so the two update together.
        """)
    }

    @Test
    func `a link the app left behind when it moved says so`() {
        #expect(LinkStatus.leftBehind.note(for: .tool) == """
        ~/.local/bin/pengki still points to where Pengki was before it moved. Install again to link it to the tool \
        inside this app.
        """)
    }

    @Test
    func `an app moved while it's open asks to be opened again, not downloaded`() {
        #expect(LinkStatus.appMoved.note(for: .tool) == """
        Pengki was moved or renamed while it was open. Quit it and open it again, so the link leads to where it is now.
        """)
    }

    @Test
    func `a folder Pengki can't look in says so`() {
        #expect(LinkStatus.unreadable.note(for: .skill(for: .codex)) == """
        Pengki can't see whether ~/.agents/skills/pengki is there, because macOS doesn't let it into that folder. \
        Check the folder's permissions, then come back here.
        """)
    }

    @Test
    func `a broken link that may be another app's says it's broken, and how to go on`() {
        #expect(LinkStatus.broken(destination: "/Applications/Old.app/pengki").note(for: .tool) == """
        ~/.local/bin/pengki is already there, a broken link to /Applications/Old.app/pengki. It could be another \
        app's, so Pengki leaves it alone. To use the tool in this app, remove that link first.
        """)
    }

    @Test(arguments: [
        LinkStatus.notInApp,
        .appMoved,
        .appNotInPlace,
        .unreadable,
        .linked,
        .taken(destination: nil),
        .broken(destination: "/opt/pengki"),
    ])
    func `only a free name, or a link the app left behind, can be installed`(status: LinkStatus) {
        #expect(LinkStatus.notLinked.canInstall)
        #expect(LinkStatus.leftBehind.canInstall)
        #expect(!status.canInstall)
    }
}
