import ServiceManagement
import SwiftUI

struct SettingsView: View {
    private static let controlWidth: CGFloat = 150

    let onRefreshIntervalChange: (RefreshInterval) -> Void

    @AppStorage(SettingsKey.labelStyle) private var labelStyle = LabelStyle.percentAndCost
    @AppStorage(SettingsKey.refreshInterval) private var refreshInterval = RefreshInterval.defaultValue
    @AppStorage(SettingsKey.blockTokenBudget) private var blockBudget = 0
    @AppStorage(SettingsKey.weeklyTokenBudget) private var weeklyBudget = 0
    @State private var launchAtLogin = SMAppService.mainApp.status == .enabled
    @State private var launchError: String?

    /// `SMAppService` only works from a real `.app` bundle, not from `swift run`.
    private let isRunningFromBundle = Bundle.main.bundleURL.pathExtension == "app"

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            row("상단바 표시") {
                Picker("상단바 표시", selection: $labelStyle) {
                    ForEach(LabelStyle.allCases) { style in
                        Text(style.title).tag(style)
                    }
                }
                .labelsHidden()
            }

            row("갱신 주기", caption: "공식 사용량 조회와 로그 재확인 주기입니다. 로그 변경은 주기와 관계없이 바로 반영됩니다.") {
                Picker("갱신 주기", selection: $refreshInterval) {
                    ForEach(RefreshInterval.allCases) { interval in
                        Text(interval.title).tag(interval)
                    }
                }
                .labelsHidden()
                .onChange(of: refreshInterval) { _, interval in
                    onRefreshIntervalChange(interval)
                }
            }

            row("블록 토큰 예산", caption: "공식 사용량을 못 가져올 때만 씁니다. 0이면 최근 8일 최대 블록을 100%로 봅니다.") {
                budgetField($blockBudget, prompt: "0 = 자동")
            }

            row("주간 토큰 예산", caption: "공식 사용량을 못 가져올 때만 씁니다. 0이면 끕니다.") {
                budgetField($weeklyBudget, prompt: "0 = 끔")
            }

            row("로그인 시 자동 실행", caption: launchCaption) {
                Toggle("로그인 시 자동 실행", isOn: $launchAtLogin)
                    .labelsHidden()
                    .toggleStyle(.switch)
                    .controlSize(.small)
                    .disabled(!isRunningFromBundle)
                    .onChange(of: launchAtLogin) { _, isEnabled in
                        handleLaunchAtLoginChange(isEnabled)
                    }
            }
        }
        .font(.callout)
    }

    private var launchCaption: String? {
        if let launchError { return launchError }
        return isRunningFromBundle ? nil : "앱 번들(.app)로 실행할 때만 설정할 수 있습니다."
    }

    private func row(
        _ title: String,
        caption: String? = nil,
        @ViewBuilder control: () -> some View
    ) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(title)
                Spacer(minLength: 12)
                control()
                    .frame(width: Self.controlWidth, alignment: .trailing)
            }
            if let caption {
                Text(caption)
                    .font(.caption2)
                    .foregroundStyle(launchError != nil && caption == launchError ? .red : .secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func budgetField(_ value: Binding<Int>, prompt: String) -> some View {
        TextField("", value: value, format: .number, prompt: Text(prompt))
            .labelsHidden()
            .textFieldStyle(.roundedBorder)
            .multilineTextAlignment(.trailing)
            .monospacedDigit()
    }

    private func handleLaunchAtLoginChange(_ isEnabled: Bool) {
        let isRegistered = SMAppService.mainApp.status == .enabled
        // Ignore the change we make ourselves when rolling back after a failure.
        guard isEnabled != isRegistered else { return }
        do {
            if isEnabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
            launchError = nil
        } catch {
            launchError = "자동 실행 설정 실패: \(error.localizedDescription)"
            launchAtLogin = isRegistered
        }
    }
}
