import Testing
@testable import PengkiApp

@Suite("The choice of the Trash")
struct TrashChoiceTests {
    @Test
    func `where each launch starts with the Trash, Settings says so`() {
        let session = "The window's checkbox changes Cleaning for one session."
        #expect(TrashChoice(startsWithTrash: false).note == session)
        #expect(TrashChoice(startsWithTrash: true).note
            == "In your own home folder, a development build starts with the Trash each time. \(session)")
    }
}
