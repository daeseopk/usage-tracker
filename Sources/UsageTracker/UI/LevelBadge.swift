import SwiftUI

/// Text + color, so the level never relies on color alone.
struct LevelBadge: View {
    let level: UsageLevel

    var body: some View {
        Text(level.label)
            .font(.caption.weight(.medium))
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(level.tint.opacity(0.18), in: Capsule())
            .foregroundStyle(level.tint)
    }
}

extension UsageLevel {
    var tint: Color {
        switch self {
        case .normal: .green
        case .warning: .orange
        case .critical: .red
        }
    }
}
