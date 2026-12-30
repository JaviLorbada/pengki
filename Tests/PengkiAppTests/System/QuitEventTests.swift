import Carbon
import Foundation
import Testing
@testable import PengkiApp

@MainActor
@Suite("Quit event")
struct QuitEventTests {
    private func event(_ id: Int, reason: Int? = nil) -> NSAppleEventDescriptor {
        let event = NSAppleEventDescriptor(
            eventClass: AEEventClass(kCoreEventClass),
            eventID: AEEventID(id),
            targetDescriptor: nil,
            returnID: AEReturnID(kAutoGenerateReturnID),
            transactionID: AETransactionID(kAnyTransactionID),
        )
        if let reason {
            event.setAttribute(
                NSAppleEventDescriptor(enumCode: OSType(reason)),
                forKeyword: AEKeyword(kAEQuitReason),
            )
        }
        return event
    }

    @Test
    func `logging out, restarting and shutting down give a reason, and other ways to quit none`() {
        for reason in [kAEReallyLogOut, kAERestart, kAEShutDown] {
            #expect(QuitEvent(self.event(Int(kAEQuitApplication), reason: Int(reason))).isFromSystem)
        }
        #expect(!QuitEvent(self.event(Int(kAEQuitApplication))).isFromSystem)
        #expect(!QuitEvent(self.event(Int(kAEOpenApplication), reason: Int(kAERestart))).isFromSystem)
        #expect(!QuitEvent(nil).isFromSystem)
    }
}
