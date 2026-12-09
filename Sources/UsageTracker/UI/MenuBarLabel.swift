import SwiftUI
import UsageCore

struct MenuBarLabel: View {
    let store: UsageStore

    @AppStorage(SettingsKey.labelStyle) private var labelStyle = LabelStyle.percentAndCost
    @AppStorage(SettingsKey.blockTokenBudget) private var customBlockBudget = 0

    var body: some View {
        HStack(spacing: 4) {
            Image(nsImage: MenuBarIcon.image)
            Text(title)
                .monospacedDigit()
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Claude Code 사용량 \(title)")
    }

    private var title: String {
        guard let snapshot = store.snapshot else { return "…" }
        let cost = UsageFormat.cost(snapshot.today.cost)
        switch labelStyle {
        case .percentAndCost: return "\(blockPercent(snapshot)) · \(cost)"
        case .percent: return blockPercent(snapshot)
        case .cost: return cost
        case .tokens: return UsageFormat.tokens(snapshot.activeBlock?.totals.totalTokens ?? 0)
        }
    }

    private func blockPercent(_ snapshot: UsageSnapshot) -> String {
        let gauge = LimitGauge.session(
            plan: store.planUsage.usage,
            fetchedAt: store.planUsage.lastKnown?.fetchedAt,
            snapshot: snapshot,
            customBudget: customBlockBudget
        )
        if let gauge { return UsageFormat.percent(gauge.ratio) }
        guard let block = snapshot.activeBlock else { return "대기" }
        return UsageFormat.tokens(block.totals.totalTokens)
    }
}
