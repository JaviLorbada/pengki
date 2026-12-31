import SwiftUI

/// What a clean asks before it starts: the alert to quit Xcode, and the
/// sheet that says what goes and what comes after.
struct CleanQuestionModifier: ViewModifier {
    @Environment(CleaningModel.self) private var cleaning
    @Environment(ScanModel.self) private var scan

    func body(content: Content) -> some View {
        let pending = self.cleaning.pendingClean
        let quit = pending.flatMap { $0.asksToQuit ? $0 : nil }
        let confirm = pending.flatMap { $0.asksToQuit ? nil : $0 }
        content
            .alert(
                quit.map { CleanPrompt.title(for: $0, moveToTrash: self.cleaning.movesToTrash($0)) } ?? "",
                isPresented: Binding(get: { quit != nil }, set: { self.shows($0, quit) }),
                presenting: quit,
            ) { pending in
                Button("Quit and Clean") {
                    Task {
                        await self.cleaning.quitAppsAndClean(pending)
                    }
                }
                if pending.hasOthers {
                    Button("Clean the Others") {
                        self.cleaning.cleanSkippingXcodeItems(pending)
                    }
                }
                Button("Cancel", role: .cancel) {}
            } message: { pending in
                Text(CleanPrompt.quitMessage(for: pending))
            }
            .sheet(item: Binding(get: { confirm }, set: { self.shows($0 != nil, confirm) })) { pending in
                CleanQuestionSheetView(
                    pending: pending,
                    question: CleanQuestion(pending, moveToTrash: self.cleaning.movesToTrash(pending)),
                )
                .environment(self.cleaning)
                .environment(self.scan)
            }
    }

    /// One that closes takes its own question away, never the next one.
    private func shows(_ shown: Bool, _ question: PendingClean?) {
        if !shown, let question, question.id == self.cleaning.pendingClean?.id {
            self.cleaning.dismissPendingClean()
        }
    }
}
