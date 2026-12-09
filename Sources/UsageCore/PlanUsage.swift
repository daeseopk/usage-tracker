import Foundation

/// One plan limit window as reported by the server (`/api/oauth/usage`, the data behind `/usage`).
public struct LimitWindow: Codable, Equatable, Sendable {
    /// 0–100.
    public let percent: Double
    public let resetsAt: Date?

    public init(percent: Double, resetsAt: Date?) {
        self.percent = percent
        self.resetsAt = resetsAt
    }
}

public struct PlanUsage: Codable, Equatable, Sendable {
    /// The 5-hour session window.
    public let session: LimitWindow?
    /// The 7-day window across all models.
    public let weekly: LimitWindow?

    public init(session: LimitWindow?, weekly: LimitWindow?) {
        self.session = session
        self.weekly = weekly
    }
}

public enum PlanUsageParseError: Error, Equatable {
    case invalidJSON
}

public enum PlanUsageParser {
    public static func parse(_ data: Data) throws(PlanUsageParseError) -> PlanUsage {
        guard let raw = try? JSONDecoder().decode(RawPlanUsage.self, from: data) else {
            throw .invalidJSON
        }
        return PlanUsage(session: raw.fiveHour.flatMap(window), weekly: raw.sevenDay.flatMap(window))
    }

    private static func window(_ raw: RawWindow) -> LimitWindow? {
        guard let percent = raw.utilizationPrecise ?? raw.utilization else { return nil }
        return LimitWindow(percent: percent, resetsAt: raw.resetsAt.flatMap(parseDate))
    }

    /// The server sends microsecond precision (`…00.005572+00:00`); Foundation's ISO 8601
    /// style accepts at most milliseconds, so the fraction is dropped before parsing.
    static func parseDate(_ value: String) -> Date? {
        let withoutFraction = value.replacingOccurrences(
            of: #"\.\d+"#,
            with: "",
            options: .regularExpression
        )
        return try? Date.ISO8601FormatStyle().parse(withoutFraction)
    }
}

// MARK: - Raw response schema (boundary types, never leave this file)

private struct RawPlanUsage: Decodable {
    let fiveHour: RawWindow?
    let sevenDay: RawWindow?

    enum CodingKeys: String, CodingKey {
        case fiveHour = "five_hour"
        case sevenDay = "seven_day"
    }
}

private struct RawWindow: Decodable {
    let utilization: Double?
    let utilizationPrecise: Double?
    let resetsAt: String?

    enum CodingKeys: String, CodingKey {
        case utilization
        case utilizationPrecise = "utilization_precise"
        case resetsAt = "resets_at"
    }
}
