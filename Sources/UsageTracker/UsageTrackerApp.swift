import AppKit
import SwiftUI

@main
struct UsageTrackerApp: App {
    @State private var store = UsageStore()

    init() {
        // No Dock icon even when launched via `swift run` (the bundle also sets LSUIElement).
        NSApplication.shared.setActivationPolicy(.accessory)
    }

    var body: some Scene {
        MenuBarExtra {
            UsagePanel(store: store)
        } label: {
            MenuBarLabel(store: store)
                .task { store.start() }
        }
        .menuBarExtraStyle(.window)
    }
}
