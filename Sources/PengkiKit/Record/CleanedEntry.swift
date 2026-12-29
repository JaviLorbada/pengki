import Foundation

/// A line of the record's file as this Pengki reads it.
enum CleanedEntry: Equatable {
    case line(CleanedLine)
    /// Not one of this Pengki's: a newer one wrote it, in another version or
    /// of something this one doesn't know, such as a new item.
    case newer
    /// Cut short, or damaged.
    case broken

    init(_ text: Data) {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        do {
            self = try .line(decoder.decode(CleanedLine.self, from: text))
        } catch let DecodingError.dataCorrupted(context)
            where ["version", "item", "to", "by"].contains(context.codingPath.last?.stringValue)
        {
            self = .newer
        } catch {
            self = .broken
        }
    }

    var line: CleanedLine? {
        if case let .line(line) = self {
            return line
        }
        return nil
    }
}
