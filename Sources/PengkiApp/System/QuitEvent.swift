import Carbon
import Foundation

/// The Apple event that asks the app to quit. macOS gives a reason when it
/// logs out, restarts or shuts down, and then waits for every app; Quit in a
/// menu, the Dock or an update gives none.
@MainActor
struct QuitEvent {
    let isFromSystem: Bool

    /// - Parameter event: the event being handled, if one is.
    init(_ event: NSAppleEventDescriptor? = NSAppleEventManager.shared().currentAppleEvent) {
        let isQuit = event?.eventClass == AEEventClass(kCoreEventClass) && event?
            .eventID == AEEventID(kAEQuitApplication)
        self.isFromSystem = isQuit && event?.attributeDescriptor(forKeyword: AEKeyword(kAEQuitReason)) != nil
    }
}
