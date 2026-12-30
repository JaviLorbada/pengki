import PengkiKit

/// What the question before an emulator goes says about it.
extension EmulatorUse {
    var cautions: [String] {
        [self.runningCaution, self.otherStart?.caution, self.unclearCaution, self.closedCaution].compactMap(\.self)
    }

    private var runningCaution: String? {
        switch self.isRunning {
        case true?:
            "It is running, so what it holds may be damaged or lost. Close it first to keep it whole."
        case false?:
            nil
        case nil:
            "\(ProductInfo.name) couldn't tell whether it is running. If it is, close it first to keep it whole."
        }
    }

    private var unclearCaution: String? {
        self.unclearFile.map {
            "\($0) is a link or can't be read, so \(ProductInfo.name) can't tell which emulator it starts. "
                + "It goes too, but nothing it links to."
        }
    }

    private var closedCaution: String? {
        self.closedFolder.map {
            "\(ProductInfo.name) can't list \($0), so a file by another name that starts this emulator would stay."
        }
    }
}

extension OtherEmulatorStart {
    fileprivate var caution: String {
        guard let folder else {
            return "\(self.file) doesn't say which emulator it starts, so it stays."
        }

        return self.isThere
            ? "\(self.file) starts another emulator, in \(folder). That one and the file stay."
            : "\(self.file) leads to a folder that isn't there now, \(folder), so it stays."
    }
}
