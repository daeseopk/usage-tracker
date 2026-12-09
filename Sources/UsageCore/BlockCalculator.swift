import Foundation

public struct UsageBlock: Equatable, Sendable {
    public let start: Date
    public let end: Date
    public let entries: [UsageEntry]

    public func isActive(at now: Date) -> Bool { now >= start && now < end }
}

/// Groups usage into 5-hour session blocks.
///
/// Approximation of the plan's rolling window (same rule as ccusage — not an official spec):
/// a block starts at the first request, floored to the hour, and lasts 5 hours. The first
/// request at or after a block's end starts the next block.
public enum BlockCalculator {
    public static let blockDuration: TimeInterval = 5 * 60 * 60

    private static let utcCalendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC") ?? .current
        return calendar
    }()

    public static func blocks(from entries: [UsageEntry]) -> [UsageBlock] {
        let sorted = entries.sorted { $0.timestamp < $1.timestamp }
        var blocks: [UsageBlock] = []
        var currentStart: Date?
        var currentEntries: [UsageEntry] = []

        for entry in sorted {
            if let start = currentStart, entry.timestamp < start.addingTimeInterval(blockDuration) {
                currentEntries.append(entry)
                continue
            }
            if let start = currentStart {
                blocks.append(makeBlock(start: start, entries: currentEntries))
            }
            currentStart = floorToHour(entry.timestamp)
            currentEntries = [entry]
        }
        if let start = currentStart {
            blocks.append(makeBlock(start: start, entries: currentEntries))
        }
        return blocks
    }

    static func floorToHour(_ date: Date) -> Date {
        utcCalendar.dateInterval(of: .hour, for: date)?.start ?? date
    }

    private static func makeBlock(start: Date, entries: [UsageEntry]) -> UsageBlock {
        UsageBlock(start: start, end: start.addingTimeInterval(blockDuration), entries: entries)
    }
}
