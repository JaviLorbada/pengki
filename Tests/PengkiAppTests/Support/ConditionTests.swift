import Testing

@MainActor
struct ConditionTests {
    /// The limit counts from the start of the run, the whole queue for the main
    /// actor included.
    @Test(.timeLimit(.minutes(5)))
    func `a condition that never holds records an issue once its time is up`() async {
        await withKnownIssue {
            await Condition { false }.met(within: .milliseconds(100))
        }
    }
}
