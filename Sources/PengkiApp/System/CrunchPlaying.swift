/// The crunch of a bite. Live, macOS plays it as a sound effect; tests
/// count the plays, so none is heard.
@MainActor
protocol CrunchPlaying {
    func play()
}
