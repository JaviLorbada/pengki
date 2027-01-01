import PengkiKit

/// What the question before a folder of Gradle's goes says about what runs.
extension GradleUse {
    var cautions: [String] {
        [self.runningCaution, self.unknownCaution].compactMap(\.self)
    }

    private var runningCaution: String? {
        let names = self.names(self.running)
        guard !names.isEmpty else {
            return nil
        }

        return "\(names.joined(separator: " and ")) \(names.count == 1 ? "is" : "are") running. "
            + "A build in progress may fail."
    }

    private var unknownCaution: String? {
        let names = self.names(self.unknown)
        guard !names.isEmpty else {
            return nil
        }

        return "\(ProductInfo.name) couldn't tell whether \(names.joined(separator: " or ")) is running. "
            + "A build in progress may fail."
    }

    private func names(_ users: Set<GradleUser>) -> [String] {
        GradleUser.allCases.filter(users.contains).map { user in
            switch user {
            case .daemon:
                "Gradle"
            case .androidStudio:
                "Android Studio"
            }
        }
    }
}
