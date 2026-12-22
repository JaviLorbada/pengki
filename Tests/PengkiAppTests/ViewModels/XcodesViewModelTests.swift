import PengkiKit
import Testing
@testable import PengkiApp

@MainActor
@Suite("Xcode versions screen")
struct XcodesViewModelTests {
    @Test
    func `the inspector shows the selected Xcode, else the one in use, else the first`() {
        var extras = sampleExtras
        extras.xcodes.reverse()
        let listings = FakeListings(extras: extras)
        let xcodes = XcodesViewModel(scan: listings, finder: RecordingFileRevealer())
        #expect(xcodes.current?.isSelected == true)
        xcodes.select(extras.xcodes[0])
        #expect(xcodes.current == extras.xcodes[0])

        extras.xcodes = extras.xcodes.map { xcode in
            var xcode = xcode
            xcode.isSelected = false
            return xcode
        }
        let other = XcodesViewModel(scan: FakeListings(extras: extras), finder: RecordingFileRevealer())
        #expect(other.current == extras.xcodes[0])
    }

    @Test
    func `the arrows move from the Xcode shown to the one below or above, stopping at either end`() {
        let xcodes = XcodesViewModel(scan: FakeListings(extras: sampleExtras), finder: RecordingFileRevealer())
        let listed = sampleExtras.xcodes
        // From the one in use, shown before any is chosen.
        #expect(xcodes.select(.down) == listed[1].path)
        #expect(xcodes.current == listed[1])
        #expect(xcodes.select(.down) == listed[1].path)
        #expect(xcodes.select(.up) == listed[0].path)
        #expect(xcodes.select(.up) == listed[0].path)
        #expect(XcodesViewModel(scan: FakeListings(), finder: RecordingFileRevealer()).select(.down) == nil)
    }

    @Test
    func `the subtitle says when the list is still coming`() {
        let listings = FakeListings()
        listings.isLoadingExtras = true
        let xcodes = XcodesViewModel(scan: listings, finder: RecordingFileRevealer())
        #expect(xcodes.subtitle == StatusText.xcodes(nil, isLoading: true))
        listings.extras = sampleExtras
        listings.isLoadingExtras = false
        #expect(xcodes.subtitle == StatusText.xcodes(sampleExtras.xcodes, isLoading: false))
    }

    @Test
    func `Reveal in Finder opens Finder on the Xcode's own folder`() {
        let finder = RecordingFileRevealer()
        let xcodes = XcodesViewModel(scan: FakeListings(extras: sampleExtras), finder: finder)
        xcodes.reveal(sampleExtras.xcodes[1])
        #expect(finder.revealed == [sampleExtras.xcodes[1].path])
    }
}
