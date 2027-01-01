import Testing

@MainActor
struct ConditionTests {
    /// Without a time limit: one counts the whole queue for the main actor too,
    /// which on a busy Mac is longer than any limit here.
    @Test
    func `a condition that never holds records an issue once its time is up`() async {
        await withKnownIssue {
            await Condition { false }.met(within: .milliseconds(100))
        }
    }
}
