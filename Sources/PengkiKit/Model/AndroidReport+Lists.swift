/// Keeping the lists right after something left them or came back, without
/// another scan.
extension AndroidReport {
    public mutating func remove(_ entry: AndroidEntry) {
        self[keyPath: self.list(of: entry)].removeAll { $0.path == entry.path }
        self.countEmulators(of: entry)
    }

    /// Back in its place, the largest first.
    public mutating func add(_ entry: AndroidEntry) {
        let list = self.list(of: entry)
        self[keyPath: list].removeAll { $0.path == entry.path }
        self[keyPath: list].append(entry)
        self[keyPath: list].sort { $0.kilobytes > $1.kilobytes }
        self.countEmulators(of: entry)
    }

    private func list(of entry: AndroidEntry) -> WritableKeyPath<AndroidReport, [AndroidEntry]> {
        switch entry.kind {
        case .studio:
            \.studios
        case .systemImage:
            \.systemImages
        case .platform:
            \.platforms
        case .buildTools:
            \.buildTools
        case .sdkPart:
            \.otherSDKParts
        case .emulator:
            \.emulators
        case .gradleCache:
            \.gradleCaches
        }
    }

    /// Counts the emulators again on the system image `emulator` runs on.
    private mutating func countEmulators(of emulator: AndroidEntry) {
        guard let image = emulator.systemImage,
              let index = self.systemImages.firstIndex(where: { $0.path == image })
        else {
            return
        }

        self.systemImages[index].emulatorCount = self.emulators.count { $0.systemImage == image }
    }
}
