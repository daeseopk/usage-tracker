import AppKit
import SwiftUI
import UsageCore

struct UsagePanel: View {
    let store: UsageStore

    @AppStorage(SettingsKey.blockTokenBudget) private var customBlockBudget = 0
    @AppStorage(SettingsKey.weeklyTokenBudget) private var weeklyBudget = 0
    @State private var isShowingSettings = false

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            header
            if isShowingSettings {
                SettingsView(onRefreshIntervalChange: handleRefreshIntervalChange)
            } else if let snapshot = store.snapshot {
                content(snapshot)
            } else {
                placeholder
            }
            Divider()
            footer
        }
        .padding(16)
        .frame(width: 340)
    }

    private var header: some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Claude Code 사용량")
                    .font(.headline)
                if let lastScanAt = store.lastScanAt {
                    Text("갱신 \(lastScanAt.formatted(.dateTime.hour().minute().second()))")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            Spacer()
            Button(action: handleRefresh) {
                Image(systemName: "arrow.clockwise")
            }
            .buttonStyle(.borderless)
            .help("지금 새로고침")
            .accessibilityLabel("새로고침")
        }
    }

    @ViewBuilder
    private func content(_ snapshot: UsageSnapshot) -> some View {
        let plan = store.planUsage.usage
        BlockSection(
            gauge: LimitGauge.session(
                plan: plan,
                fetchedAt: store.planUsage.lastKnown?.fetchedAt,
                snapshot: snapshot,
                customBudget: customBlockBudget
            ),
            block: snapshot.activeBlock,
            now: snapshot.generatedAt
        )
        if let weekly = LimitGauge.weekly(
            plan: plan,
            fetchedAt: store.planUsage.lastKnown?.fetchedAt,
            snapshot: snapshot,
            customBudget: weeklyBudget
        ) {
            WeeklyLimitRow(title: "주간 한도", gauge: weekly, now: snapshot.generatedAt)
        }
        ForEach(plan?.scoped ?? []) { limit in
            WeeklyLimitRow(
                title: "주간 한도 · \(limit.name)",
                gauge: LimitGauge.scoped(limit, fetchedAt: store.planUsage.lastKnown?.fetchedAt),
                now: snapshot.generatedAt
            )
        }
        if let error = store.planUsage.error {
            Label(planErrorText(error), systemImage: "exclamationmark.triangle")
                .font(.caption2)
                .foregroundStyle(.orange)
        }
        Divider()
        VStack(spacing: 8) {
            PeriodRow(title: "오늘", totals: snapshot.today)
            PeriodRow(title: "최근 7일", totals: snapshot.lastSevenDays)
        }
        if !snapshot.byModel.isEmpty {
            Divider()
            VStack(alignment: .leading, spacing: 6) {
                Text("모델별 · 최근 7일")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                ForEach(snapshot.byModel) { usage in
                    ModelRow(usage: usage)
                }
            }
        }
        if snapshot.lastSevenDays.unpricedRequestCount > 0 {
            Text("가격표에 없는 모델 요청 \(snapshot.lastSevenDays.unpricedRequestCount)건은 비용에서 제외됨")
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
    }

    private func planErrorText(_ error: PlanUsageError) -> String {
        guard let retryAt = store.planRetryAt, retryAt > Date() else {
            return "공식 사용량: \(error.message)"
        }
        return "공식 사용량: \(error.message) · \(retryAt.formatted(date: .omitted, time: .shortened))에 재시도"
    }

    private var placeholder: some View {
        Text(store.hasLogDirectory ? "로그를 읽는 중…" : "~/.claude/projects 폴더를 찾을 수 없습니다.")
            .font(.callout)
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, minHeight: 80)
    }

    private var footer: some View {
        HStack {
            Button(isShowingSettings ? "완료" : "설정", action: handleToggleSettings)
            Spacer()
            Text("비용은 API 가격 기준 추정")
                .font(.caption2)
                .foregroundStyle(.tertiary)
            Spacer()
            Button("종료", action: handleQuit)
                .keyboardShortcut("q")
        }
        .controlSize(.small)
    }

    private func handleRefresh() {
        store.refreshAll(isManual: true)
    }

    private func handleRefreshIntervalChange(_ interval: RefreshInterval) {
        store.setRefreshInterval(interval)
    }

    private func handleToggleSettings() {
        isShowingSettings.toggle()
    }

    private func handleQuit() {
        NSApplication.shared.terminate(nil)
    }
}
