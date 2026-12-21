/// A light tick under the finger resting on the trackpad. Live, the
/// trackpad gives it; tests count the ticks, so none is felt.
@MainActor
protocol TrackpadTicking {
    func tick()
}
