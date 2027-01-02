import PengkiKit
import Testing
@testable import PengkiApp

@Suite("The question before one big thing goes to the Trash")
struct LargeThingQuestionTests {
    private let size = SizeText.of(kilobytes: 9_000_000)

    private func question(
        _ path: String = "/h/Work/Trip",
        _ kind: LargeThingKind = .folder,
        contents: LargeThingContents = LargeThingContents(kilobytes: 9_000_000),
        app: String? = nil,
    ) -> LargeThingQuestion {
        let thing = LargeThing(path: path, kind: kind, kilobytes: 1)
        let found = FoundThing(thing: thing, app: app.map { KeepingApp(name: $0, path: "/Applications/\($0).app") })
        return LargeThingQuestion(found, contents: contents, home: "/h")
    }

    @Test
    func `it says which one, how much, where, and that it can come back, and has nothing to add`() {
        let question = self.question("/h/Movies/Trip.mov", .video)
        #expect(question.title == "Move “Trip.mov” to the Trash?")
        #expect(question.detail == "\(self.size), in Movies. You can put it back until you empty the Trash.")
        #expect(question.cautions.isEmpty)
        #expect(question.action == QuestionAction(title: "Move to Trash", outcome: .canComeBack))
        #expect(self.question("/h/Trip.mov", .video).detail.contains("in your home folder."))
    }

    @Test(arguments: [
        (LargeThingKind.video, ["Atlas"], "Atlas has it open. Close it there first, or you may lose changes."),
        (.folder, ["Atlas", "Kite"], "Atlas and Kite have it open. Close it there first, or you may lose changes."),
        (
            .folder,
            ["A", "B", "C", "D", "E"],
            "A, B, C and 2 more have it open. Close it there first, or you may lose changes.",
        ),
        (.app, ["Kite"], "Kite is open. Quit it first, or it may stop working."),
        (.app, ["Atlas", "Kite"], "Atlas and Kite are open. Quit them first, or they may stop working."),
    ])
    func `it names the programs that have it open, and what to do first`(
        kind: LargeThingKind,
        programs: [String],
        caution: String,
    ) {
        let contents = LargeThingContents(kilobytes: 9, programs: programs)
        #expect(self.question("/h/Work/Kite.app", kind, contents: contents).cautions == [caution])
    }

    @Test(arguments: [
        (true, [], "“Trip” is a git repository. Its edits and commits go too."),
        (false, ["Notes"], "“Trip” holds a git repository, Notes. Its edits and commits go too."),
        (false, ["api", "web"], "“Trip” holds 2 git repositories, api and web. Their edits and commits go too."),
        (
            true,
            ["api", "web"],
            "“Trip” is a git repository. It also holds 2 git repositories, api and web. "
                + "Their edits and commits go too.",
        ),
    ])
    func `it says which git repositories go`(isOne: Bool, inside: [String], caution: String) {
        let contents = LargeThingContents(kilobytes: 9, isRepository: isOne, repositories: inside)
        #expect(self.question(contents: contents).cautions == [caution])
    }

    @Test
    func `it says which Xcode archives go`() {
        let words = {
            self.question(contents: LargeThingContents(kilobytes: 9, isArchive: $0, archives: $1)).cautions.first
        }
        #expect(words(true, []) == "“Trip” is an Xcode archive. It may be the only copy of a build that shipped.")
        #expect(words(false, ["A"])?.hasPrefix("“Trip” holds an Xcode archive, A. It may be") == true)
        #expect(words(false, ["A", "B"])?.hasPrefix("“Trip” holds 2 Xcode archives, A and B. Each may be") == true)
    }

    @Test
    func `what an app keeps says which app loses it`() {
        let cautions = { self.question("/h/Library/Containers/x", .appData, app: $0).cautions }
        #expect(cautions("Podcasts") == ["Podcasts loses what it keeps there."])
        #expect(cautions(nil) == ["Its app loses what it keeps there."])
    }

    @Test
    func `when Pengki couldn't look at all of it, neither the size nor the rest claims to be all`() {
        let question = self.question(contents: LargeThingContents(kilobytes: 9_000_000, isComplete: false))
        #expect(question.detail.hasPrefix("At least \(self.size), in Work."))
        #expect(question.cautions == ["Pengki couldn't look at all of it, so there may be more in it than this says."])
    }

    @Test
    func `when Pengki couldn't measure any of it, the size is unknown, not zero`() {
        let detail = { self.question(contents: LargeThingContents(kilobytes: 0, isComplete: $0)).detail }
        #expect(detail(false) == "Size unknown, in Work. You can put it back until you empty the Trash.")
        #expect(detail(true).hasPrefix("0 KB, in Work."), "an empty one is measured")
    }
}
