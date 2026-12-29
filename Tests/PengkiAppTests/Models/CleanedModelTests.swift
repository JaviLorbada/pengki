import Foundation
import PengkiKit
import Testing
@testable import PengkiApp

@MainActor
@Suite("The record of what was cleaned, in memory")
struct CleanedModelTests {
    private let store = FakeCleanedRecord()

    private func line(_ kilobytes: Int64, by source: CleanedLine.Source = .app) -> CleanedLine {
        CleanedLine(date: Date(), item: .npmCache, kilobytes: kilobytes, to: .trash, by: source)
    }

    @Test
    func `what the app writes down is there at once, and what others add once it is read again`() async throws {
        let model = CleanedModel(store: self.store)
        #expect(model.history == nil, "not read yet, which isn't nothing cleaned")
        try await model.add([self.line(1)])
        #expect(model.history?.lines.map(\.kilobytes) == [1])

        self.store.lines.append(self.line(2, by: .tool))
        await model.refresh()
        #expect(model.history?.lines.map(\.kilobytes) == [1, 2])
        #expect(!model.isUnreadable && model.unwritten == 0)
    }

    @Test
    func `what can't be written down is counted, and a record that can't be read is no empty one`() async throws {
        let model = CleanedModel(store: self.store)
        try await model.add([self.line(1)])
        self.store.answer = .refuses
        await #expect(throws: FakeCleanedRecord.Refused.self) { try await model.add([self.line(2), self.line(3)]) }
        #expect(model.unwritten == 2)
        #expect(model.history?.lines.count == 1)

        await model.refresh()
        #expect(model.isUnreadable && model.history == nil)
        self.store.answer = .keeps
        await model.refresh()
        #expect(!model.isUnreadable && model.history != nil)
        #expect(model.unwritten == 2, "it still misses those")
    }

    @Test
    func `a read that ends after a newer one changes nothing`() async throws {
        let model = CleanedModel(store: self.store)
        self.store.heldRead = 1
        let late = Task {
            await model.refresh()
        }
        await Condition { self.store.reads == 1 }.met()
        try await model.add([self.line(1)])
        self.store.heldRead = nil
        await late.value
        #expect(model.history?.lines.count == 1)
    }
}
