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

        @Bindable var monitor = monitor
        Picker(AutoKill.menuLabel(thresholdGB: monitor.autoKillThresholdGB), selection: $monitor.autoKillThresholdGB) {
            Text("Off").tag(Int?.none)
            ForEach(AutoKill.thresholdOptionsGB, id: \.self) { gb in
                Text("Above \(gb)GB").tag(Int?.some(gb))
            }
        }
        if let lastAutoKill = monitor.lastAutoKill {
            Text("Last auto-killed \(lastAutoKill.formatted(date: .omitted, time: .shortened))")
        }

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
