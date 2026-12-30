import SwiftUI

extension VerticalAlignment {
    /// The middle of a text's first line, however many it has. Anything with
    /// one line or none, such as a check mark, is lined up by its middle.
    static let firstLine = VerticalAlignment(FirstLine.self)

    private enum FirstLine: AlignmentID {
        static func defaultValue(in context: ViewDimensions) -> CGFloat {
            let otherLines = context[.lastTextBaseline] - context[.firstTextBaseline]
            return (context.height - otherLines) / 2
        }
    }
}
