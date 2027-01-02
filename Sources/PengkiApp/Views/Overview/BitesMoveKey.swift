import SwiftUI

/// Whether a bite in a view still moves, or has yet to go in.
struct BitesMoveKey: PreferenceKey {
    static let defaultValue = false

    static func reduce(value: inout Bool, nextValue: () -> Bool) {
        value = value || nextValue()
    }
}
