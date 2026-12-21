import AppKit

/// The Force Touch trackpad's own haptics. macOS keeps them back while no
/// finger rests on it, on a trackpad without them, and with Force Click and
/// haptic feedback off in System Settings.
@MainActor
struct HapticTrackpad: TrackpadTicking {
    /// As the next frame reaches the screen, so it is felt as it is seen.
    func tick() {
        NSHapticFeedbackManager.defaultPerformer.perform(.generic, performanceTime: .drawCompleted)
    }
}
