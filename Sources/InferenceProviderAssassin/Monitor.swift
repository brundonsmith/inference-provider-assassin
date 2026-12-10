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
    private(set) var lastAutoKill: Date?
    private(set) var launchesAtLogin = SMAppService.mainApp.status == .enabled

    /// Auto-kill threshold in GB; nil means off. Persisted across launches.
    var autoKillThresholdGB: Int? {
        didSet {
            UserDefaults.standard.set(autoKillThresholdGB ?? 0, forKey: Self.thresholdKey)
            snoozedUntil = nil
            Task { await autoKillIfNeeded() }
        }
    }

    private var snoozedUntil: Date?

    var title: String { Display.title(totalBytes: totalBytes) }

    private static let pollInterval = Duration.seconds(10)
    private static let thresholdKey = "autoKillThresholdGB"

    init() {
        let stored = UserDefaults.standard.integer(forKey: Self.thresholdKey)
        autoKillThresholdGB = stored > 0 ? stored : nil
        Task { [weak self] in
            while !Task.isCancelled {
                await self?.poll()
                try? await Task.sleep(for: Self.pollInterval)
            }
        }
    }

    private func poll() async {
        await sample()
        await autoKillIfNeeded()
    }

    private func sample() async {
        do {
            let sample = try await System.sampleTarget()
            totalBytes = sample?.bytes
            processCount = sample?.count ?? 0
        } catch {
            lastError = "Couldn't read memory: \(error.localizedDescription)"
        }
    }

    func kill() async {
        _ = await performKill()
    }

    private func autoKillIfNeeded() async {
        guard !isKilling,
              AutoKill.shouldKill(
                  totalBytes: totalBytes,
                  thresholdGB: autoKillThresholdGB,
                  now: .now,
                  snoozedUntil: snoozedUntil
              )
        else { return }
        switch await performKill() {
        case .killed:
            lastAutoKill = .now
        case .cancelled, .failed:
            snoozedUntil = Date.now.addingTimeInterval(AutoKill.snoozeAfterFailure)
        }
    }

    private func performKill() async -> System.KillOutcome {
        isKilling = true
        defer { isKilling = false }
        let outcome = await System.killTarget()
        switch outcome {
        case .killed:
            lastError = nil
        case .cancelled:
            break
        case .failed(let message):
            lastError = "Kill failed: \(message.trimmingCharacters(in: .whitespacesAndNewlines))"
        }
        await sample()
        return outcome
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
