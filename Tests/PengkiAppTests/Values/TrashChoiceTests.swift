import Testing
@testable import PengkiApp

@Suite("The choice of the Trash")
struct TrashChoiceTests {
    @Test
    func `where the Trash is all there is, the checkbox and Settings say why`() {
        let fixed = TrashChoice(isFixed: true)
        #expect(fixed.title(wide: true) == "Move to Trash, always in a development build")
        #expect(fixed.title(wide: false) == "Move to Trash")
        #expect(fixed.note == "A development build deletes nothing for good in your own home folder.")

        let free = TrashChoice(isFixed: false)
        #expect(free.title(wide: true) == "Move to Trash, so anything can be put back")
        #expect(free.help == "Off deletes for good, after asking")
        #expect(free.note == "The window's checkbox changes Cleaning for one session.")
    }
}
