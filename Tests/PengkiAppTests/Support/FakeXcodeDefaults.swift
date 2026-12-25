import PengkiKit

/// Xcode's settings with a DerivedData location of the test's choice.
struct FakeXcodeDefaults: XcodeDefaultsReading {
    let location: String

    func customDerivedDataLocation() async -> String { self.location }
}
