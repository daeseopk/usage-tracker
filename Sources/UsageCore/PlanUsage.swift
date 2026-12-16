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

/// A weekly limit that applies to a single model (e.g. Fable), on top of the all-models one.
public struct ScopedLimit: Codable, Equatable, Sendable, Identifiable {
    public let name: String
    public let window: LimitWindow

    public var id: String { name }

    public init(name: String, window: LimitWindow) {
        self.name = name
        self.window = window
    }
}

public struct PlanUsage: Codable, Equatable, Sendable {
    /// The 5-hour session window.
    public let session: LimitWindow?
    /// The 7-day window across all models.
    public let weekly: LimitWindow?

    /// Per-model 7-day windows. Empty when the plan has none.
    public let scoped: Array<ScopedLimit>

    public init(session: LimitWindow?, weekly: LimitWindow?, scoped: Array<ScopedLimit> = []) {
        self.session = session
        self.weekly = weekly
        self.scoped = scoped
    }

    /// `scoped` is absent from values cached by older versions of the app.
    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            session: try container.decodeIfPresent(LimitWindow.self, forKey: .session),
            weekly: try container.decodeIfPresent(LimitWindow.self, forKey: .weekly),
            scoped: try container.decodeIfPresent(Array<ScopedLimit>.self, forKey: .scoped) ?? []
        )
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
        return PlanUsage(
            session: raw.fiveHour.flatMap(window),
            weekly: raw.sevenDay.flatMap(window),
            scoped: (raw.limits ?? []).compactMap(scopedLimit)
        )
    }

    private static let weeklyScopedKind = "weekly_scoped"

    private static func scopedLimit(_ raw: LossyLimit) -> ScopedLimit? {
        guard let limit = raw.value,
              limit.kind == weeklyScopedKind,
              let name = limit.scope?.model?.displayName,
              let percent = limit.percentPrecise ?? limit.percent
        else { return nil }
        let resetsAt = limit.resetsAt.flatMap(parseDate)
        return ScopedLimit(name: name, window: LimitWindow(percent: percent, resetsAt: resetsAt))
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
    let limits: Array<LossyLimit>?

    enum CodingKeys: String, CodingKey {
        case fiveHour = "five_hour"
        case sevenDay = "seven_day"
        case limits
    }

    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        fiveHour = try container.decodeIfPresent(RawWindow.self, forKey: .fiveHour)
        sevenDay = try container.decodeIfPresent(RawWindow.self, forKey: .sevenDay)
        // Optional extra: a schema change here must not take down the main windows.
        limits = try? container.decode(Array<LossyLimit>.self, forKey: .limits)
    }
}

/// Decodes to `nil` instead of failing, so one unknown entry does not drop the whole array.
private struct LossyLimit: Decodable {
    let value: RawLimit?

    init(from decoder: any Decoder) {
        value = try? RawLimit(from: decoder)
    }
}

private struct RawLimit: Decodable {
    struct Scope: Decodable {
        struct Model: Decodable {
            let displayName: String?

            enum CodingKeys: String, CodingKey {
                case displayName = "display_name"
            }
        }

        let model: Model?
    }

    let kind: String
    let percent: Double?
    let percentPrecise: Double?
    let resetsAt: String?
    let scope: Scope?

    enum CodingKeys: String, CodingKey {
        case kind, percent, scope
        case percentPrecise = "percent_precise"
        case resetsAt = "resets_at"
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
