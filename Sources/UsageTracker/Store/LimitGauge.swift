import Foundation
import UsageCore

/// A "% of limit" value ready for display, with where it came from.
struct LimitGauge: Equatable {
    enum Source: Equatable {
        /// From the server, identical to `/usage`.
        case official(fetchedAt: Date?)
        /// Local estimate against a budget (used when the official value is unavailable).
        case estimate(BudgetSource)
    }

    /// 1.0 = 100%.
    let ratio: Double
    let resetsAt: Date?
    let source: Source

    var caption: String {
        switch source {
        case .official(let fetchedAt):
            fetchedAt.map { "공식 사용량 · \(UsageFormat.ago(Date().timeIntervalSince($0))) 갱신" }
                ?? "공식 사용량 (/usage와 동일)"
        case .estimate(let budget): "\(budget.caption) · 예산 \(UsageFormat.tokens(budget.tokens))"
        }
    }

    static func session(
        plan: PlanUsage?,
        fetchedAt: Date?,
        snapshot: UsageSnapshot?,
        customBudget: Int
    ) -> LimitGauge? {
        if let window = plan?.session {
            return LimitGauge(
                ratio: window.percent / 100,
                resetsAt: window.resetsAt,
                source: .official(fetchedAt: fetchedAt)
            )
        }
        guard let snapshot,
              let block = snapshot.activeBlock,
              let budget = BudgetSource.block(customTokens: customBudget, snapshot: snapshot)
        else { return nil }
        return LimitGauge(
            ratio: Double(block.totals.totalTokens) / Double(budget.tokens),
            resetsAt: block.end,
            source: .estimate(budget)
        )
    }

    static func scoped(_ limit: ScopedLimit, fetchedAt: Date?) -> LimitGauge {
        LimitGauge(
            ratio: limit.window.percent / 100,
            resetsAt: limit.window.resetsAt,
            source: .official(fetchedAt: fetchedAt)
        )
    }

    static func weekly(
        plan: PlanUsage?,
        fetchedAt: Date?,
        snapshot: UsageSnapshot?,
        customBudget: Int
    ) -> LimitGauge? {
        if let window = plan?.weekly {
            return LimitGauge(
                ratio: window.percent / 100,
                resetsAt: window.resetsAt,
                source: .official(fetchedAt: fetchedAt)
            )
        }
        guard let snapshot, customBudget > 0 else { return nil }
        return LimitGauge(
            ratio: Double(snapshot.lastSevenDays.totalTokens) / Double(customBudget),
            resetsAt: nil,
            source: .estimate(.custom(customBudget))
        )
    }
}
