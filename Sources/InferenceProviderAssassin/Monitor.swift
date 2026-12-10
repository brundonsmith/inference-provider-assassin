import AssassinCore
import Foundation
import Observation
import ServiceManagement

@MainActor
@Observable
final class Monitor {
    private(set) var totalBytes: UInt64?
    private(set) var processCount = 0
    private(set) var isKilling = false
    private(set) var lastError: String?
    private(set) var launchesAtLogin = SMAppService.mainApp.status == .enabled

    var title: String { Display.title(totalBytes: totalBytes) }

    private static let pollInterval = Duration.seconds(10)

    init() {
        Task { [weak self] in
            while !Task.isCancelled {
                await self?.refresh()
                try? await Task.sleep(for: Self.pollInterval)
            }
        }
    }

    func refresh() async {
        do {
            let sample = try await System.sampleTarget()
            totalBytes = sample?.bytes
            processCount = sample?.count ?? 0
        } catch {
            lastError = "Couldn't read memory: \(error.localizedDescription)"
        }
    }

    func kill() async {
        isKilling = true
        defer { isKilling = false }
        switch await System.killTarget() {
        case .killed:
            lastError = nil
        case .cancelled:
            break
        case .failed(let message):
            lastError = "Kill failed: \(message.trimmingCharacters(in: .whitespacesAndNewlines))"
        }
        await refresh()
    }

    func setLaunchesAtLogin(_ enabled: Bool) {
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
        } catch {
            lastError = "Launch at login: \(error.localizedDescription)"
        }
        launchesAtLogin = SMAppService.mainApp.status == .enabled
    }
}
