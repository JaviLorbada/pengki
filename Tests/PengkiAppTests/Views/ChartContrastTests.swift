import SwiftUI
import Testing
@testable import PengkiApp

@Suite("Chart contrast")
struct ChartContrastTests {
    private let standard = ChartContrast(.standard)
    private let increased = ChartContrast(.increased)

    @Test
    func `with Increase Contrast segments sit further apart, and what is faded draws stronger`() {
        #expect(self.increased.ringGap > self.standard.ringGap)
        #expect(self.increased.blockEdgeWidth > self.standard.blockEdgeWidth)
        let faded: [KeyPath<ChartContrast, Double>] = [\.dimmed, \.lastScan, \.measuring, \.pending, \.notPointedAt]
        for tone in faded {
            #expect(self.increased[keyPath: tone] > self.standard[keyPath: tone])
        }
        let environment = EnvironmentValues()
        for tone in [\ChartContrast.placeholder, \.cleaned, \.line, \.baseLine] {
            #expect(self.increased[keyPath: tone].resolve(in: environment).opacity
                > self.standard[keyPath: tone].resolve(in: environment).opacity * 1.8)
        }
    }
}
