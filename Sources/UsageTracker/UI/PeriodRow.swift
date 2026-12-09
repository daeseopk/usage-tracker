import SwiftUI
import UsageCore

struct PeriodRow: View {
    let title: String
    let totals: UsageTotals

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title)
                .font(.callout.weight(.medium))
            Spacer()
            VStack(alignment: .trailing, spacing: 1) {
                Text(UsageFormat.cost(totals.cost))
                    .font(.callout.weight(.semibold))
                Text("\(UsageFormat.tokens(totals.totalTokens)) 토큰 · 요청 \(totals.requestCount)건")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .monospacedDigit()
        }
        .help(breakdown)
    }

    private var breakdown: String {
        [
            "입력 \(UsageFormat.tokens(totals.inputTokens))",
            "출력 \(UsageFormat.tokens(totals.outputTokens))",
            "캐시 쓰기 \(UsageFormat.tokens(totals.cacheWriteTokens))",
            "캐시 읽기 \(UsageFormat.tokens(totals.cacheReadTokens))",
        ].joined(separator: " · ")
    }
}
