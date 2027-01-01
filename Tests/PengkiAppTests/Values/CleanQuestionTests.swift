import Foundation
import PengkiKit
import Testing
@testable import PengkiApp

@Suite("Clean question")
struct CleanQuestionTests {
    /// Items as big as their place: the first is 1 GB, the second 2 GB.
    private func question(_ items: [Item], moveToTrash: Bool = true) -> CleanQuestion {
        let results = items.enumerated().map { ItemResult($1, kilobytes: self.gigabytes($0 + 1)) }
        let pending = PendingClean(items: items, stage: .confirm, rows: [Item: ScanRow](measured: results))
        return CleanQuestion(pending, moveToTrash: moveToTrash)
    }

    private func gigabytes(_ count: Int) -> Int64 {
        Int64(count) * 1_000_000_000 / 1024
    }

    private func size(_ count: Int) -> String {
        SizeText.of(kilobytes: self.gigabytes(count))
    }

    @Test
    func `each cost has a line, the dearest first, with its items largest first and their size`() {
        let question = self.question([.compilationCache, .derivedData, .homebrew, .npmCache])
        #expect(question.lines == [
            CleanQuestionLine(kind: .download, names: "npm cache", size: self.size(4)),
            CleanQuestionLine(kind: .rebuild, names: "DerivedData and compilation cache", size: self.size(3)),
            CleanQuestionLine(kind: .removedByItsTool, names: "Homebrew's old versions", size: self.size(3)),
        ])
        #expect(question.cautions.isEmpty)
    }

    @Test
    func `past three, a line names the two largest and counts the rest`() {
        let three = self.question([.cargoBuilds, .swiftpmBuilds, .derivedData])
        #expect(three.lines.map(\.names) == ["DerivedData, .build folders and Cargo target folders"])
        let five = self.question([.cargoBuilds, .xcodeBuilds, .gradleBuilds, .swiftpmBuilds, .derivedData])
        #expect(five.lines.map(\.names) == ["DerivedData, .build folders and 3 more"])
    }

    @Test(arguments: [true, false])
    func `everything at once is three lines, whose sizes add up to the title's`(moveToTrash: Bool) {
        let question = self.question(Item.allCases, moveToTrash: moveToTrash)
        #expect(question.lines.count == 3)
        let all = self.size((1...Item.allCases.count).reduce(0, +))
        #expect(question.title == (moveToTrash ? "Clean \(all)?" : "Delete \(all) for good?"))
        #expect(question.lines.last?.kind == (moveToTrash ? .removedByItsTool : .nothing))
    }

    @Test
    func `it says where it goes, and what the Trash can't hold`() {
        let asked: [([Item], String)] = [
            ([.derivedData], "It goes to the Trash, so you can put it back."),
            ([.derivedData, .homebrew], "It goes to the Trash, except Homebrew's part."),
            ([.derivedData, .simulators], "It goes to the Trash, except the simulators."),
            (
                [.derivedData, .simulators, .homebrew],
                "It goes to the Trash, except the simulators and Homebrew's part.",
            ),
            ([.homebrew], "Homebrew removes these itself."),
            ([.simulators], "Xcode removes these itself."),
            ([.simulators, .homebrew], "Xcode and Homebrew remove these themselves."),
        ]
        for (items, words) in asked {
            #expect(self.question(items).destination == words)
            #expect(!self.question(items).deletes)
            #expect(self.question(items, moveToTrash: false).destination == "None of it can be put back.")
            #expect(self.question(items, moveToTrash: false).deletes)
        }
    }

    @Test
    func `with the Trash off, what its tool removes is no exception`() {
        let line = self.question([.simulators, .homebrew], moveToTrash: false).lines.first
        #expect(line?.kind == .nothing)
        #expect(line?.names == "Homebrew's old versions and simulators without a runtime")
        #expect(line?.kind.after == "Nothing to redo")
        #expect(self.question([.simulators]).lines.first?.names == "Simulators without a runtime")
    }

    @Test
    func `folders ticked in an item are one line, with their size and its cost`() {
        let modules = ItemResult(
            item: .nodeModules,
            paths: ["/code/site/node_modules"],
            kilobytes: 40,
            location: "~/code",
            folderKilobytes: ["/code/site/node_modules": 40],
        )
        let pending = CleanPrompt.partsQuestion(
            [.folder("/code/site/node_modules")],
            of: .nodeModules,
            in: modules,
            xcodeOpen: false,
            stage: .confirm,
        )
        #expect(CleanQuestion(pending, moveToTrash: false).lines == [
            CleanQuestionLine(kind: .download, names: "site/node_modules", size: SizeText.of(kilobytes: 40)),
        ])
    }

    @Test
    func `a folder with an archive that also just changed has both said`() {
        let now = Date(timeIntervalSince1970: 1_792_396_800)
        let archives = [XcodeArchive(path: "/code/Atlas/build/App.xcarchive", created: now)]
        let atlas = UncountedFolder(path: "/code/Atlas/build", kilobytes: 40, lastChange: now, archives: archives)
        let pending = CleanPrompt.partsQuestion(
            [.folder(atlas.path)],
            of: .xcodeBuilds,
            in: ItemResult(item: .xcodeBuilds, paths: [], kilobytes: 0, location: "", uncounted: [atlas]),
            xcodeOpen: false,
            now: now,
            stage: .confirm,
        )
        let question = CleanQuestion(pending, moveToTrash: true)
        #expect(question.lines.map(\.kind) == [.archived])
        #expect(question.cautions.map { $0.prefix(11) } == ["Atlas/build", "It changed "])
    }
}
