import SwiftUI
import UsageCore

struct ModelRow: View {
    let usage: ModelUsage

    var body: some View {
        HStack {
            Text(displayName)
                .font(.caption)
            Spacer()
            Text(UsageFormat.tokens(usage.totals.totalTokens))
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(Pricing.price(for: usage.model) == nil ? "$?" : UsageFormat.cost(usage.totals.cost))
                .font(.caption.weight(.medium))
                .frame(minWidth: 56, alignment: .trailing)
        }
        .monospacedDigit()
    }

    private var displayName: String {
        usage.model.hasPrefix("claude-") ? String(usage.model.dropFirst("claude-".count)) : usage.model
    }
}
