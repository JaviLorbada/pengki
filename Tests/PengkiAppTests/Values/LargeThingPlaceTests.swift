import Testing
@testable import PengkiApp

@Suite("Where a big thing is, in words")
struct LargeThingPlaceTests {
    @Test(arguments: [
        ("/h/me/Documents/Trip", "Documents"), ("/h/me/Documents/Clients/Trip", "Documents/Clients"),
        ("/h/me/Library/CloudStorage/Dropbox/Trip", "Dropbox"),
        ("/h/me/Library/CloudStorage/OneDrive-Personal/Work/Trip", "OneDrive/Work"),
        ("/h/me/Library/CloudStorage/Trip", "Library/CloudStorage"),
        ("/h/me/Library/Mobile Documents/com~apple~CloudDocs/Trip", "iCloud Drive"),
        ("/h/me/Trip", "Home folder"),
    ])
    func `in the home folder it goes by the folder people know`(_ path: String, _ title: String) {
        #expect(LargeThingPlace(of: path, home: "/h/me").title == title)
    }

    @Test(arguments: [
        ("/Applications/Kite.app", "Applications"), ("/Applications/Games/Kite.app", "Applications/Games"),
        ("/Library/Kite", "/Library"), ("/h/mel/Trip", "/h/mel"),
    ])
    func `outside it, only Applications goes without its slash`(_ path: String, _ title: String) {
        #expect(LargeThingPlace(of: path, home: "/h/me").title == title)
    }

    @Test
    func `a folder on its own goes by the same names`() {
        #expect(LargeThingPlace(folder: "/h/me/Library/CloudStorage/Dropbox", home: "/h/me").title == "Dropbox")
        #expect(LargeThingPlace(folder: "/h/me/Downloads", home: "/h/me").title == "Downloads")
    }

    @Test
    func `in a sentence only the home folder changes its words`() {
        #expect(LargeThingPlace(of: "/h/me/Trip", home: "/h/me").inSentence == "your home folder")
        #expect(LargeThingPlace(of: "/h/me/Movies/Trip", home: "/h/me").inSentence == "Movies")
    }

    @Test
    func `without a home folder a path stays whole`() {
        #expect(LargeThingPlace(of: "/h/me/Movies/Trip", home: "").title == "/h/me/Movies")
    }
}
