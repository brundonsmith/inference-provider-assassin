import AssassinCore
import SwiftUI

@main
struct InferenceProviderAssassinApp: App {
    @State private var monitor = Monitor()

    var body: some Scene {
        MenuBarExtra {
            MenuContent(monitor: monitor)
        } label: {
            Text(monitor.title)
        }
        .menuBarExtraStyle(.menu)
    }
}

private struct MenuContent: View {
    let monitor: Monitor

    var body: some View {
        if monitor.processCount > 1 {
            Text("\(monitor.processCount) instances running")
        }
        if let error = monitor.lastError {
            Text(error)
        }

        Button(monitor.isKilling ? "Killing…" : "Kill \(Target.processName)") {
            Task { await monitor.kill() }
        }
        .disabled(monitor.isKilling || monitor.totalBytes == nil)

        Divider()

        Toggle("Launch at Login", isOn: Binding(
            get: { monitor.launchesAtLogin },
            set: { monitor.setLaunchesAtLogin($0) }
        ))

        Button("Quit") {
            NSApplication.shared.terminate(nil)
        }
        .keyboardShortcut("q")
    }
}
