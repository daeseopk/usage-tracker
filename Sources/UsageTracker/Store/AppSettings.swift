import Foundation
import UsageCore

enum SettingsKey {
    static let blockTokenBudget = "blockTokenBudget"
    static let weeklyTokenBudget = "weeklyTokenBudget"
    static let labelStyle = "labelStyle"
    static let refreshInterval = "refreshIntervalSeconds"
}

/// How often logs are rescanned and the official plan usage is polled.
/// Log file changes are still picked up immediately through FSEvents.
enum RefreshInterval: Int, CaseIterable, Identifiable {
    case thirtySeconds = 30
    case oneMinute = 60
    case twoMinutes = 120
    case fiveMinutes = 300
    case tenMinutes = 600

    static let defaultValue = RefreshInterval.oneMinute

    var id: Int { rawValue }

    var title: String {
        rawValue < 60 ? "\(rawValue)초" : "\(rawValue / 60)분"
    }

    var duration: Duration { .seconds(rawValue) }

    static func stored(in defaults: UserDefaults = .standard) -> RefreshInterval {
        RefreshInterval(rawValue: defaults.integer(forKey: SettingsKey.refreshInterval)) ?? defaultValue
    }
}

enum LabelStyle: String, CaseIterable, Identifiable {
    case percentAndCost
    case percent
    case cost
    case tokens

    var id: String { rawValue }

    var title: String {
        switch self {
        case .percentAndCost: "세션 % + 오늘 비용"
        case .percent: "세션 %"
        case .cost: "오늘 비용"
        case .tokens: "세션 토큰"
        }
    }
}

/// Where a "% used" number comes from. Shown next to every percentage, because no
/// official remaining-limit value exists in the local logs.
enum BudgetSource: Equatable {
    case custom(Int)
    case largestRecentBlock(Int)

    var tokens: Int {
        switch self {
        case .custom(let value), .largestRecentBlock(let value): value
        }
    }

    var caption: String {
        switch self {
        case .custom: "사용자 지정 예산 기준 추정치"
        case .largestRecentBlock: "최근 8일 최대 블록 기준 추정치"
        }
    }

    /// `customTokens` 0 means "automatic".
    static func block(customTokens: Int, snapshot: UsageSnapshot) -> BudgetSource? {
        if customTokens > 0 { return .custom(customTokens) }
        let largest = snapshot.largestFinishedBlockTokens
        return largest > 0 ? .largestRecentBlock(largest) : nil
    }
}

enum UsageLevel {
    case normal
    case warning
    case critical

    init(ratio: Double) {
        switch ratio {
        case ..<0.7: self = .normal
        case ..<0.9: self = .warning
        default: self = .critical
        }
    }

    var label: String {
        switch self {
        case .normal: "여유"
        case .warning: "주의"
        case .critical: "한도 근접"
        }
    }
}
