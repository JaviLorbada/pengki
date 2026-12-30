/// The question about quitting during a clean. Live, an alert of its own, as
/// the window may be closed; tests answer it themselves.
@MainActor
protocol QuitAsking: AnyObject {
    /// Asks, and returns the answer; nil once the question was taken back.
    func ask(_ prompt: QuitPrompt) async -> QuitAnswer?
    /// Changes the words of the question being asked.
    func update(_ prompt: QuitPrompt)
    /// Closes the question unanswered, if one is being asked.
    func takeBack()
}
