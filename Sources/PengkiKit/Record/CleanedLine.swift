public import Foundation

/// One clean, or one Put Back, in the record of what was cleaned: of which
/// item, or of a big thing that is in none, and how much, never which folder.
public struct CleanedLine: Codable, Sendable, Equatable {
    /// The shapes of a line this Pengki reads. Another one doesn't decode.
    enum Version: Int, Codable {
        case one = 1
    }

    public enum Destination: String, Codable, Sendable {
        case trash
        case forGood = "for-good"
    }

    /// Which of Pengki's two ways to clean it was.
    public enum Source: String, Codable, Sendable {
        case app
        case tool
    }

    /// Its names in the file.
    private enum CodingKeys: String, CodingKey {
        case version
        case date
        case putBack
        case subject = "item"
        case kilobytes
        case atLeast
        case to
        case by
    }

    let version: Version
    /// When it happened.
    public let date: Date
    /// For a Put Back, when what came back was cleaned; nil for a clean.
    public let putBack: Date?
    private let subject: CleanedSubject
    /// How much went or came back; nil when unknown, never zero for that.
    public let kilobytes: Int64?
    /// Whether `kilobytes` is only what is known of it, and there may be more.
    public let atLeast: Bool
    public let to: Destination
    public let by: Source

    public init(
        date: Date,
        putBack: Date? = nil,
        item: Item?,
        kilobytes: Int64?,
        atLeast: Bool = false,
        to: Destination,
        by: Source,
    ) {
        self.version = .one
        self.date = date
        self.putBack = putBack
        self.subject = item.map(CleanedSubject.item) ?? .largeThing
        self.kilobytes = kilobytes
        self.atLeast = atLeast
        self.to = to
        self.by = by
    }

    /// Nil for a big thing that someone moved to the Trash on its own.
    public var item: Item? {
        if case let .item(item) = self.subject {
            return item
        }
        return nil
    }

    /// The day it counts on: a Put Back takes from the day of its clean, so
    /// no stretch of time ever has more put back than cleaned.
    public var counted: Date {
        self.putBack ?? self.date
    }

    /// What it adds to what was cleaned, less than zero for a Put Back.
    public var change: Int64? {
        self.kilobytes.map { self.putBack == nil ? $0 : -$0 }
    }
}
