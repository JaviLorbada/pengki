import AppKit

/// The question about quitting during a clean, as an alert over the app.
@MainActor
final class QuitAlert: QuitAsking {
    private var alert: NSAlert?

    /// The alert runs from the run loop, not from this task: a task runs on
    /// the main queue, and an alert that waited there would hold up the clean.
    func ask(_ prompt: QuitPrompt) async -> QuitAnswer? {
        let alert = self.makeAlert(prompt)
        self.alert = alert
        let response = await withCheckedContinuation { continuation in
            RunLoop.main.perform(inModes: [.common]) {
                MainActor.assumeIsolated {
                    guard self.alert != nil else {
                        continuation.resume(returning: NSApplication.ModalResponse.stop)
                        return
                    }

                    NSApplication.shared.activate()
                    continuation.resume(returning: alert.runModal())
                }
            }
        }
        self.alert = nil
        return switch response {
        case .alertFirstButtonReturn:
            .finishItem
        case .alertSecondButtonReturn:
            .cancel
        case .alertThirdButtonReturn:
            .quitNow
        default:
            nil
        }
    }

    func update(_ prompt: QuitPrompt) {
        guard let alert, alert.informativeText != prompt.message else {
            return
        }

        alert.informativeText = prompt.message
        alert.layout()
    }

    func takeBack() {
        guard let alert else {
            return
        }

        self.alert = nil
        guard NSApplication.shared.modalWindow === alert.window else {
            return
        }

        NSApplication.shared.stopModal(withCode: .stop)
        // The alert closes with the next event, which may be long in coming.
        if let event = NSEvent.otherEvent(
            with: .applicationDefined,
            location: .zero,
            modifierFlags: [],
            timestamp: 0,
            windowNumber: 0,
            context: nil,
            subtype: 0,
            data1: 0,
            data2: 0,
        ) {
            NSApplication.shared.postEvent(event, atStart: true)
        }
    }

    private func makeAlert(_ prompt: QuitPrompt) -> NSAlert {
        let alert = NSAlert()
        alert.messageText = prompt.title
        alert.informativeText = prompt.message
        alert.addButton(withTitle: "Finish, Then Quit")
        alert.addButton(withTitle: "Cancel")
        alert.addButton(withTitle: "Quit Now")
        // Logging out goes ahead with the question open.
        alert.window.preventsApplicationTerminationWhenModal = false
        return alert
    }
}
