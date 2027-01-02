import Foundation
import Observation
import PengkiKit

/// The biggest things' part for moving one that no other screen lists to the
/// Trash: what keeps one there, the question, and Put Back. One at a time, and
/// only to the Trash, whatever the Trash toggle says.
@MainActor
@Observable
final class BigThingRemoval {
    /// What the sheet asks about; the sheet shows while it is set.
    private(set) var asked: AskedLargeThing?
    /// What is being looked through, moved or put back; nil otherwise.
    private(set) var busy: Work?
    /// Why the last one stayed, or couldn't come back.
    private(set) var problem: String?
    /// Whether each one the inspector showed can go.
    private var verdicts: [LargeThing.ID: Verdict] = [:]
    private let large: any LargeThingsFinding & LargeThingMoving
    private let listings: any Listings

    /// What is happening to one.
    struct Work: Equatable {
        let id: LargeThing.ID
        /// "Looking at what is in it…"
        let text: String
    }

    enum Verdict: Equatable {
        case canGo
        /// Why it can't, as a sentence.
        case stays(because: String)
    }

    init(large: any LargeThingsFinding & LargeThingMoving, listings: any Listings) {
        self.large = large
        self.listings = listings
    }

    /// Why none can go or come back right now; nil when one can. While a look
    /// runs, one that moved could be listed again as if it were still there.
    var block: LocalizedStringResource? {
        if let block = self.listings.removalBlock {
            return block
        }
        guard self.large.look == .ended else {
            return "Wait for Pengki to finish looking."
        }

        return self.busy == nil ? nil : "Wait for the last one to finish."
    }

    /// Nil until `inspect(_:)` looked.
    func verdict(on found: FoundThing) -> Verdict? {
        self.verdicts[found.id]
    }

    /// Asks whether `found` can go at all, for the inspector to offer it or
    /// say why not.
    func inspect(_ found: FoundThing) async {
        let protection = await self.large.protection(of: found)
        self.verdicts[found.id] = protection.map { .stays(because: $0.sentence) } ?? .canGo
    }

    /// Looks at what is in `found`, then asks. One that can't go says why.
    func ask(about found: FoundThing) async {
        guard self.block == nil, self.asked == nil, !found.isInTrash else {
            return
        }

        self.problem = nil
        let told = await self.work("Looking at what is in it…", on: found) { await self.large.check(found) }
        self.ask(about: found, told: told)
    }

    /// The question closed: nothing happens.
    func dismiss() {
        self.asked = nil
    }

    /// Moves what was asked about. When there is more in it than the question
    /// said, it stays and is asked about again.
    func confirm(_ asked: AskedLargeThing) async {
        self.asked = nil
        if let block = self.block {
            self.problem = String(localized: block)
            return
        }

        let removal = await self.work("Moving it to the Trash…", on: asked.found) {
            await self.large.moveToTrash(asked.found, told: asked.told)
        }
        switch removal {
        case .moved:
            break
        case let .changed(told, _):
            self.ask(about: asked.found, told: told, isAgain: true)
        case let .stayed(warning):
            self.problem = warning
        case nil:
            self.problem = "“\(asked.found.name)” stays: there is no home folder to scan."
        }
    }

    func putBack(_ found: FoundThing) async {
        guard self.block == nil else {
            return
        }

        self.problem = nil
        let outcome = await self.work("Putting it back…", on: found) { await self.large.putBack(found) }
        self.problem = outcome.flatMap { PutBackNote($0, name: found.name).text }
    }

    private func ask(about found: FoundThing, told: LargeThingCheck?, isAgain: Bool = false) {
        guard let told, let asked = AskedLargeThing(found, told: told, home: self.home, isAgain: isAgain) else {
            self.problem = "“\(found.name)” stays. \(told?.protection?.sentence ?? "Pengki couldn't look at it.")"
            return
        }

        self.asked = asked
    }

    private func work<Answer>(_ text: String, on found: FoundThing, _ work: () async -> Answer) async -> Answer {
        self.busy = Work(id: found.id, text: text)
        defer { self.busy = nil }
        return await work()
    }

    private var home: String {
        self.listings.policy?.homeReal ?? ""
    }
}
