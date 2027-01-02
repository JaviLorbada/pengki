import Foundation
import PengkiKit
import Testing
@testable import PengkiApp

/// Whether a line is still being written, which a quit waits for.
@MainActor
@Suite("Writing the record")
struct RecordWriterTests {
    private let record = FakeCleanedRecord()

    private func line(_ item: Item) -> CleanedLine {
        CleanedLine(date: Date(timeIntervalSince1970: 0), item: item, kilobytes: 1, to: .trash, by: .app)
    }

    @Test(arguments: [FakeCleanedRecord.Answer.keeps, .refuses])
    func `it is writing from the moment it is asked until the record answers`(answer: FakeCleanedRecord.Answer) async {
        self.record.answer = answer
        let writer = RecordWriter(record: self.record)
        #expect(!writer.isWriting)
        writer.write([self.line(.npmCache)])
        #expect(writer.isWriting)
        await Condition { !writer.isWriting }.met()
        #expect(self.record.lines == [self.line(.npmCache)])
    }

    @Test(arguments: [true, false])
    func `it is writing from before what it writes down happens, also when nothing did`(isLine: Bool) async {
        let writer = RecordWriter(record: self.record)
        await writer.write {
            #expect(writer.isWriting)
            return isLine ? self.line(.npmCache) : nil
        }
        #expect(writer.isWriting == isLine)
        await Condition { !writer.isWriting }.met()
        #expect(self.record.lines == (isLine ? [self.line(.npmCache)] : []))
    }

    @Test
    func `it is writing until the last of several is in`() async {
        self.record.answer = .never
        let writer = RecordWriter(record: self.record)
        writer.write([self.line(.npmCache)])
        writer.write([self.line(.derivedData)])
        await Condition { self.record.lines.count == 2 }.met()
        #expect(writer.isWriting)
        self.record.answer = .keeps
        await Condition { !writer.isWriting }.met()
    }
}
