import PengkiKit
import Testing
@testable import PengkiApp

@Suite("A library of Photos, Mail or Messages")
struct AppLibraryTests {
    private func thing(_ path: String, _ kind: LargeThingKind = .library) -> LargeThing {
        LargeThing(path: path, kind: kind, kilobytes: 1)
    }

    private func question(_ path: String, cloud: String? = nil) -> LargeThingQuestion {
        let contents = LargeThingContents(kilobytes: 9, cloud: cloud)
        return LargeThingQuestion(FoundThing(thing: self.thing(path)), contents: contents, home: "/h")
    }

    @Test
    func `it is known by where it is, and nothing else is taken for one`() {
        #expect(AppLibrary(self.thing("/h/Pictures/Photos Library.photoslibrary")) == .photos)
        #expect(AppLibrary(self.thing("/h/Library/Mail")) == .mail)
        #expect(AppLibrary(self.thing("/h/Library/Messages")) == .messages)
        #expect(AppLibrary(self.thing("/h/Movies/Trip.fcpbundle")) == nil)
        #expect(AppLibrary(self.thing("/h/Work/Library/Mail", .folder)) == nil)
    }

    @Test(arguments: [
        ("/h/Pictures/Family.photoslibrary", "Move “Family” to the Trash?", "pictures, videos and albums", "iCloud"),
        ("/h/Library/Mail", "Move what Mail keeps on this Mac to the Trash?", "On My Mac", "your mail accounts"),
        ("/h/Library/Messages", "Move what Messages keeps on this Mac to the Trash?", "conversations", "iCloud"),
    ])
    func `its question says what goes, and that Pengki can't tell where else it is`(
        path: String,
        title: String,
        loss: String,
        elsewhere: String,
    ) throws {
        let question = self.question(path)
        #expect(question.title == title)
        let caution = try #require(question.cautions.first)
        #expect(question.cautions.count == 1)
        #expect(caution.contains(loss))
        #expect(caution.contains("Pengki can't tell whether \(elsewhere)"))
    }

    @Test
    func `in a cloud's folder, the question says it goes from there too`() {
        let cautions = self.question("/h/Pictures/Family.photoslibrary", cloud: "Dropbox").cautions
        #expect(cautions.first == "It goes from Dropbox too, and from your other devices.")
        #expect(!cautions.joined().contains("can't tell"))
        #expect(self.question("/h/Movies/Trip.mov", cloud: "iCloud").cautions.count == 1)
    }
}
