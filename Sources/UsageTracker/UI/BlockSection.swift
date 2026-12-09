import SwiftUI
import UsageCore

/// The 5-hour session: % of the limit, reset countdown, and local cost / burn rate.
struct BlockSection: View {
    let gauge: LimitGauge?
    let block: ActiveBlock?
    let now: Date

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("현재 세션 (5시간)")
                .font(.caption)
                .foregroundStyle(.secondary)
            if gauge == nil && block == nil {
                Text("활성 세션 없음 · 다음 요청부터 새 세션이 시작됩니다")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            } else {
                headline
                if let gauge {
                    ProgressView(value: min(gauge.ratio, 1))
                        .tint(UsageLevel(ratio: gauge.ratio).tint)
                        .accessibilityLabel("세션 사용률 \(UsageFormat.percent(gauge.ratio))")
                }
                details
                if let gauge {
                    Text(gauge.caption)
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                }
            }
        }
    }

    private var headline: some View {
        HStack(alignment: .firstTextBaseline) {
            if let gauge {
                let level = UsageLevel(ratio: gauge.ratio)
                Text(UsageFormat.percent(gauge.ratio))
                    .font(.system(size: 34, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                LevelBadge(level: level)
            } else if let block {
                Text(UsageFormat.tokens(block.totals.totalTokens))
                    .font(.system(size: 34, weight: .semibold, design: .rounded))
                    .monospacedDigit()
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 2) {
                Text(UsageFormat.cost(block?.totals.cost ?? 0))
                    .font(.title3.weight(.medium))
                    .monospacedDigit()
                Text("\(UsageFormat.tokens(block?.totals.totalTokens ?? 0)) 토큰")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var details: some View {
        Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 4) {
            if let resetsAt = gauge?.resetsAt ?? block?.end {
                GridRow {
                    Text("리셋까지").foregroundStyle(.secondary)
                    Text("\(UsageFormat.duration(resetsAt.timeIntervalSince(now))) (\(resetsAt.formatted(date: .omitted, time: .shortened)))")
                }
            }
            if let block {
                GridRow {
                    Text("소모 속도").foregroundStyle(.secondary)
                    Text("분당 \(UsageFormat.tokens(Int(block.burnRatePerMinute))) 토큰")
                }
            }
        }
        .font(.caption)
        .monospacedDigit()
    }
}
