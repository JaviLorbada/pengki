import Foundation
import PengkiKit

/// The part of an item opened from the biggest things, which the inspector
/// points out until another item is selected. It says nothing of what a
/// clean takes: only a tick does.
struct OpenedPart: Equatable {
    let item: Item
    let part: ItemPart

    /// The line of `result`'s inspector it is on: a folder in DerivedData that
    /// is no project's is on the one for the rest.
    func line(in result: ItemResult) -> ItemPart {
        result.listed(self.part)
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
