import PengkiKit
import SwiftUI
import Testing
@testable import PengkiApp

@MainActor
@Suite("The sheet before one big thing goes to the Trash")
struct LargeThingQuestionSheetViewTests {
    @Test
    func `it says all of the question, and its yes is Move to Trash`() {
        let thing = LargeThing(path: "/h/Work/Atlas", kind: .folder, kilobytes: 1)
        let contents = LargeThingContents(kilobytes: 9_000_000, isRepository: true, programs: ["Kite"])
        let question = LargeThingQuestion(FoundThing(thing: thing), contents: contents, home: "/h")
        let sheet = LargeThingQuestionSheetView(question: question) {}
        let tree = AccessibilityTree(sheet, width: CleanQuestionSheetView.width, height: 400)
        let texts = tree.all.map { "\($0.label)\($0.value)" }
        #expect(question.cautions.count == 2)
        for text in [question.title, question.detail] + question.cautions + ["Cancel", "Move to Trash"] {
            #expect(texts.contains(text), "\(texts)")
        }
    }
}
