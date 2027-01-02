import PengkiKit

/// What the question before one big thing goes to the Trash says: which one,
/// how much and where it is, and a sentence for each thing that needs care.
/// None of it stops anyone: the person decides.
struct LargeThingQuestion: Equatable {
    /// "Move “Trip.mov” to the Trash?"
    let title: String
    /// "22.7 GB, in Movies. You can put it back until you empty the Trash."
    let detail: String
    /// The programs that have it open, what someone could lose, and what
    /// Pengki couldn't see.
    let cautions: [String]
    /// It only ever goes to the Trash, also with a caution.
    let action = QuestionAction(title: "Move to Trash", outcome: .canComeBack)

    /// The most a sentence names, so the sheet fits the screen.
    private static let most = 4

    /// - Parameters:
    ///   - contents: what would go, as Pengki just saw it.
    ///   - home: the home folder, resolved.
    ///   - isAgain: whether there was more in it after the last yes.
    init(_ found: FoundThing, contents: LargeThingContents, home: String, isAgain: Bool = false) {
        let place = LargeThingPlace(of: found.thing.path, home: home).inSentence
        let size = contents.measuredKilobytes.map {
            "\(contents.isComplete ? "" : "At least ")\(SizeText.of(kilobytes: $0))"
        } ?? "Size unknown"
        self.title = AppLibrary(found.thing)?.storeTitle ?? "Move “\(found.name)” to the Trash?"
        self.detail = "\(size), in \(place). You can put it back until you empty the Trash."
        self.cautions = [
            isAgain ? "It changed since you answered, so Pengki asks again." : nil,
            Self.open(contents.programs, isApp: found.thing.kind == .app),
            contents.cloud.map { "It goes from \($0) too, and from your other devices." },
            found.thing.kind == .appData ? "\(found.app?.name ?? "Its app") loses what it keeps there." : nil,
            AppLibrary(found.thing)?.loss(cloud: contents.cloud),
            Self.repositories(contents, name: found.name),
            Self.archives(contents, name: found.name),
            Self.unseen(contents),
        ].compactMap(\.self)
    }

    /// What `programs` have open, and what to do first. An app that is open
    /// runs from what would move.
    private static func open(_ programs: [String], isApp: Bool) -> String? {
        guard !programs.isEmpty else {
            return nil
        }

        let isOne = programs.count == 1
        return isApp
            ? "\(self.names(programs)) \(isOne ? "is" : "are") open. Quit \(isOne ? "it" : "them") first, "
                + "or \(isOne ? "it" : "they") may stop working."
            : "\(self.names(programs)) \(isOne ? "has" : "have") it open. Close it there first, "
                + "or you may lose changes."
    }

    /// In the words a clean's question has for a folder Xcode didn't make.
    private static func repositories(_ contents: LargeThingContents, name: String) -> String? {
        let inside = contents.repositories
        guard contents.isRepository || !inside.isEmpty else {
            return nil
        }

        let many = inside.count == 1 ? "a git repository" : "\(inside.count) git repositories"
        let isOne = inside.count + (contents.isRepository ? 1 : 0) == 1
        let holds = contents.isRepository ? "It also holds" : "“\(name)” holds"
        return [
            contents.isRepository ? "“\(name)” is a git repository." : nil,
            inside.isEmpty ? nil : "\(holds) \(many), \(self.names(inside)).",
            "\(isOne ? "Its" : "Their") edits and commits go too.",
        ]
        .compactMap(\.self)
        .joined(separator: " ")
    }

    private static func archives(_ contents: LargeThingContents, name: String) -> String? {
        guard !contents.isArchive else {
            return "“\(name)” is an Xcode archive. It may be the only copy of a build that shipped."
        }

        let inside = contents.archives
        return switch inside.count {
        case 0:
            nil
        case 1:
            "“\(name)” holds an Xcode archive, \(inside[0]). It may be the only copy of a build that shipped."
        default:
            "“\(name)” holds \(inside.count) Xcode archives, \(self.names(inside)). "
                + "Each may be the only copy of a build that shipped."
        }
    }

    private static func unseen(_ contents: LargeThingContents) -> String? {
        contents.isComplete
            ? nil
            : "Pengki couldn't look at all of it, so there may be more in it than this says."
    }

    private static func names(_ list: [String]) -> String {
        CleanPrompt.names(
            list.count > self.most
                ? list.prefix(self.most - 1) + ["\(list.count - self.most + 1) more"]
                : list,
        )
    }
}
