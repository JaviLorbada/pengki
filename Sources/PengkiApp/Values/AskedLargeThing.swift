import PengkiKit

/// The question about moving one big thing to the Trash, while it is asked.
struct AskedLargeThing: Identifiable, Equatable {
    let found: FoundThing
    /// What Pengki found in it, which is all that may go.
    let told: LargeThingCheck
    let question: LargeThingQuestion

    var id: LargeThing.ID {
        self.found.id
    }

    /// Nil when it can't go.
    /// - Parameters:
    ///   - home: the home folder, resolved.
    ///   - isAgain: whether there was more in it after the last yes.
    init?(_ found: FoundThing, told: LargeThingCheck, home: String, isAgain: Bool = false) {
        guard let contents = told.contents else {
            return nil
        }

        self.found = found
        self.told = told
        self.question = LargeThingQuestion(found, contents: contents, home: home, isAgain: isAgain)
    }
}
