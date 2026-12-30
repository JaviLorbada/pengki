import PengkiKit
import Testing
@testable import PengkiApp

@Suite("Clean notices")
struct CleanNoticeTests {
    @Test
    func `apps that didn't quit are named, and nothing was cleaned`() {
        let notice = CleanNotice.notQuit([.xcode, .simulator])
        #expect(notice.title == "Xcode and Simulator didn't quit")
        #expect(notice.message.hasPrefix("Nothing was cleaned. Quit them yourself"))
    }

    @Test
    func `apps opened since the question are named`() {
        let notice = CleanNotice.appsOpen([.xcode])
        #expect(notice.title == "Nothing was cleaned")
        #expect(notice.message == "Xcode is open.")
    }

    @Test
    func `a scan that took the rows asks to clean again after it`() {
        let notice = CleanNotice.rowsTaken
        #expect(notice.title == "Nothing was cleaned")
        #expect(notice.message == "A scan started before you answered. Clean again once it's done.")
    }

    @Test
    func `a few things left alone come a blank line apart, and nothing left alone says nothing`() {
        let notice = CleanNotice.leftAlone([
            LeftAlone(item: .derivedData, lines: ["Skipped DerivedData: Xcode is open."]),
            LeftAlone(item: .npmCache, lines: ["Couldn't remove ~/x."]),
        ])
        #expect(notice.title == "Some things were left alone")
        #expect(notice.message == "Skipped DerivedData: Xcode is open.\n\nCouldn't remove ~/x.")
        #expect(notice.list.isEmpty, "nothing more to show")
        #expect(!notice.isEmpty)
        #expect(CleanNotice.leftAlone([LeftAlone(item: .npmCache, lines: [])]).isEmpty)
    }

    @Test
    func `what was already gone comes after what was left alone, and both weren't cleaned`() {
        let line = "npm cache: already gone, so there was nothing to clean."
        let builds = (1...5).map { "Couldn't fully delete ~/Projects/app\($0)/.build" }
        let notice = CleanNotice.leftAlone([LeftAlone(item: .swiftpmBuilds, lines: builds)], gone: [line])
        #expect(notice.title == "Some things weren't cleaned")
        #expect(notice.message == "SwiftPM .build folders: 5 folders were left alone.\n\n\(line)")
        #expect(notice.list == builds + [line])
    }

    @Test
    func `many things left alone come one an item, and the list holds every one`() {
        let builds = (1...300).map { "Couldn't fully delete ~/Projects/app\($0)/.build" }
        let notice = CleanNotice.leftAlone([
            LeftAlone(item: .derivedData, lines: ["Skipped Xcode DerivedData: Xcode is open."]),
            LeftAlone(item: .swiftpmBuilds, lines: builds),
            LeftAlone(item: .npmCache, lines: []),
        ])
        #expect(notice.message == "Skipped Xcode DerivedData: Xcode is open.\n\nSwiftPM .build folders: 300 folders "
            + "were left alone.")
        #expect(notice.list == ["Skipped Xcode DerivedData: Xcode is open."] + builds)
    }

    @Test
    func `a thing whose reason runs to several lines keeps them together`() {
        let notice = CleanNotice.leftAlone([
            LeftAlone(item: .derivedData, lines: ["Skipped Xcode DerivedData: Xcode is open.\nQuit it first."]),
            LeftAlone(item: .npmCache, lines: ["Couldn't remove ~/x."]),
        ])
        #expect(notice.message == "Skipped Xcode DerivedData: Xcode is open.\nQuit it first.\n\nCouldn't remove ~/x.")
    }

    @Test
    func `more than four items left alone show three, and how many more, a blank line apart`() {
        let items: [Item] = [.derivedData, .compilationCache, .swiftpmCache, .npmCache, .toolCaches]
        let notice = CleanNotice.leftAlone(items.map { LeftAlone(item: $0, lines: ["\($0.name) stayed."]) })
        #expect(notice.message == "Xcode DerivedData stayed.\n\nShared Xcode compilation cache stayed.\n\n"
            + "SwiftPM package cache stayed.\n\nAnd 2 more.")
        #expect(notice.list.count == 5)
    }

    @Test
    func `folders not put back are listed a blank line apart, with every reason, and none says nothing`() {
        let notice = CleanNotice.notPutBack(["~/a", "~/b"])
        #expect(notice.title == "Some folders couldn't be put back")
        #expect(notice.message.contains("or Pengki can't tell if the ones in the Trash are the same."))
        #expect(notice.message.hasSuffix("Look for them there:\n\n~/a\n\n~/b"))
        #expect(notice.list.isEmpty)
        #expect(CleanNotice.notPutBack([]).isEmpty)
    }

    @Test
    func `where something else from the Trash stands, the notice says that, and not to look in the Trash`() {
        let line = "Something else, probably from the Trash, is now at ~/a. "
            + "Pengki can't tell where the folder you cleaned is now."
        let tilde = { (path: String) in path.replacing("/h", with: "~") }
        let alone = CleanNotice(PutBackOutcome(failed: ["/h/a"], strays: ["/h/a"]), tilde: tilde)
        #expect(alone.message == line)
        #expect(!alone.isEmpty)

        let both = CleanNotice(PutBackOutcome(failed: ["/h/a", "/h/b"], strays: ["/h/a"]), tilde: tilde)
        #expect(both.message.hasPrefix("\(line)\n\nThe folder that held them changed"))
        #expect(both.message.hasSuffix("Look for them there:\n\n~/b"))
    }

    @Test
    func `folders not put back are told apart by why: something new there, or gone from the Trash`() {
        let putBack = PutBackOutcome(failed: ["/h/a", "/h/b"], replaced: ["/h/a"], missing: ["/h/b"])
        let notice = CleanNotice(putBack) { $0.replacing("/h", with: "~") }
        #expect(notice.message == """
        Something new is in the same place, and Pengki never replaces it. Still in the Trash:

        ~/a

        No longer in the Trash, so Pengki can't put back:

        ~/b
        """)
        #expect(!notice.isEmpty)
        #expect(!CleanNotice.notPutBack([], missing: ["~/b"]).isEmpty)
    }

    @Test
    func `Show All keeps each folder under why it couldn't come back, in the message's order`() {
        let folders = { (name: String) in (1...5).map { "~/\(name)\($0)" } }
        let notice = CleanNotice.notPutBack(
            folders("other"),
            strays: ["~/stray"],
            replaced: folders("new"),
            missing: folders("gone"),
        )
        let list = notice.list
        #expect(list.count == 1 + 3 * 6)
        #expect(list[0].hasPrefix("Something else, probably from the Trash, is now at ~/stray."))
        #expect(list[1].hasPrefix("Something new is in the same place"))
        #expect(Array(list[2...6]) == folders("new"))
        #expect(list[7] == "No longer in the Trash, so Pengki can't put back:")
        #expect(Array(list[8...12]) == folders("gone"))
        #expect(list[13].hasPrefix("The folder that held them changed"))
        #expect(Array(list[14...]) == folders("other"))
        #expect([1, 7, 13].allSatisfy { notice.message.contains(list[$0]) }, "the message's own words")
    }

    @Test
    func `Show All has no reason with nothing under it`() {
        let folders = (1...5).map { "~/gone\($0)" }
        let notice = CleanNotice.notPutBack([], missing: folders)
        #expect(notice.list == ["No longer in the Trash, so Pengki can't put back:"] + folders)
    }

    @Test(arguments: [(3, 2, false), (5, 1, true), (1, 5, true)])
    func `the list is there only when the message leaves out strays or folders`(
        strays: Int,
        folders: Int,
        isListed: Bool,
    ) {
        let notice = CleanNotice.notPutBack(
            (0..<folders).map { "~/folder\($0)" },
            strays: (0..<strays).map { "~/stray\($0)" },
        )
        #expect(notice.message.contains("more.") == isListed)
        #expect(notice.list.count == (isListed ? strays + 1 + folders : 0), "with the reason for the folders")
    }

    @Test
    func `many folders not put back show three, and the list holds every one`() {
        let folders = (1...46).map { "~/Projects/app\($0)/.build" }
        let notice = CleanNotice.notPutBack(folders)
        #expect(notice.message.hasSuffix(
            "Look for them there:\n\n~/Projects/app1/.build\n\n~/Projects/app2/.build\n\n"
                + "~/Projects/app3/.build\n\nAnd 43 more.",
        ))
        #expect(Array(notice.list.dropFirst()) == folders)
    }

    @Test
    func `Show All's text holds every line a blank line apart, and nothing when the message says everything`() {
        let notice = CleanNotice.leftAlone([
            LeftAlone(item: .derivedData, lines: ["Skipped Xcode DerivedData: Xcode is open.\nQuit it first."]),
            LeftAlone(item: .swiftpmBuilds, lines: ["~/a", "~/b", "~/c", "~/d"]),
        ])
        let text = "Skipped Xcode DerivedData: Xcode is open.\nQuit it first.\n\n~/a\n\n~/b\n\n~/c\n\n~/d"
        #expect(notice.listText == text)
        #expect(CleanNotice.notPutBack(["~/a", "~/b"]).listText.isEmpty)
    }
}
