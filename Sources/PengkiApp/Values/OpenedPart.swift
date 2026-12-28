import Foundation
import PengkiKit

/// The part of an item opened from the biggest things, which the inspector
/// points out until another item is selected. It says nothing of what a
/// clean takes: only a tick does.
struct OpenedPart: Equatable {
    let item: Item
    let part: ItemPart

    /// The line of `result`'s inspector it is on: a folder in DerivedData that
    /// is no project's is on the one for the rest. Nil once a clean or a new
    /// scan leaves it out, or when the scan didn't say what the rest holds.
    func line(in result: ItemResult) -> ItemPart? {
        guard case let .folder(path) = self.part else {
            return result.kilobytes(of: self.part) > 0 ? self.part : nil
        }
        guard let derivedData = result.derivedData else {
            return result.paths.contains(path) || result.keeps(self.part) ? self.part : nil
        }

        let line = result.listed(self.part)
        return line != .other || derivedData.otherFolders?[path] != nil ? line : nil
    }

    /// What its line says, for VoiceOver too, with its own name where the
    /// line is for the rest.
    func note(in result: ItemResult) -> String {
        guard case let .folder(path) = self.part, self.line(in: result) == .other else {
            return "Opened from Biggest things"
        }

        return "Opened from Biggest things: \(URL(fileURLWithPath: path).lastPathComponent)"
    }
}
