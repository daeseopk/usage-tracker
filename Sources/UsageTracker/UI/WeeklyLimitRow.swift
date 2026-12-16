import SwiftUI
import UsageCore

struct WeeklyLimitRow: View {
    let title: String
    let gauge: LimitGauge
    let now: Date

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline) {
                Text(title)
                    .font(.callout.weight(.medium))
                LevelBadge(level: UsageLevel(ratio: gauge.ratio))
                Spacer()
                Text(UsageFormat.percent(gauge.ratio))
                    .font(.callout.weight(.semibold))
                    .monospacedDigit()
            }
            ProgressView(value: min(gauge.ratio, 1))
                .tint(UsageLevel(ratio: gauge.ratio).tint)
                .accessibilityLabel("\(title) 사용률 \(UsageFormat.percent(gauge.ratio))")
            if let resetsAt = gauge.resetsAt {
                Text("리셋 \(resetsAt.formatted(.dateTime.month().day().weekday(.abbreviated).hour().minute())) · \(UsageFormat.duration(resetsAt.timeIntervalSince(now))) 남음")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }
        }
    }
}
