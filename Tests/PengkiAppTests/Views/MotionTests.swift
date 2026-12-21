import SwiftUI
import Testing
@testable import PengkiApp

@MainActor
@Suite("Motion")
struct MotionTests {
    @Test
    func `things land in 0.4 seconds, never with the default spring, which draws on once it looks done`() {
        #expect(Motion.animation() == (Motion.reduced ? nil : .easeInOut(duration: 0.4)))
    }
}
