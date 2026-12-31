import Foundation

extension String {
    /// Whether a program made this name up, such as a UUID or a hash, so it
    /// says nothing to a person. A year or a date is a person's.
    var isMachineName: Bool {
        if UUID(uuidString: self) != nil {
            return true
        }

        let isNumber = self.count > 8 && self.allSatisfy(\.isNumber)
        return isNumber || (self.count >= 16 && self.allSatisfy(\.isHexDigit))
    }
}
