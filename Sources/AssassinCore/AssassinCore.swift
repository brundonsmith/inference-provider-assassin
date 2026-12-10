import Foundation

/// The process we're watching.
public enum Target {
    public static let displayName = "Inference Provider"
    public static let processName = "TGOnDeviceInferenceProviderService"
    public static let executablePath =
        "/System/Library/ExtensionKit/Extensions/TGOnDeviceInferenceProviderService.appex/Contents/MacOS/TGOnDeviceInferenceProviderService"
}

// MARK: - Reading memory from `top`

/// `top` is setuid root on macOS, so unlike `proc_pid_rusage` it can read the
/// memory footprint of processes owned by other users (this one runs as
/// `_modelmanagerd`). Its MEM column is the same "Memory" figure Activity
/// Monitor shows.
public enum Top {
    public static let path = "/usr/bin/top"

    public static func arguments(pids: [Int32]) -> [String] {
        ["-l", "1"] + pids.flatMap { ["-pid", String($0)] } + ["-stats", "pid,mem"]
    }

    /// Parses `top -l 1 ... -stats pid,mem` output into bytes per pid.
    /// Rows before the `PID MEM` header line are ignored.
    public static func parseMemory(_ output: String) -> [Int32: UInt64] {
        let lines = output.split(whereSeparator: \.isNewline)
        let rows = lines.drop { !$0.trimmingCharacters(in: .whitespaces).hasPrefix("PID") }.dropFirst()
        let pairs: [(Int32, UInt64)] = rows.compactMap { line in
            let fields = line.split(whereSeparator: \.isWhitespace)
            guard fields.count >= 2,
                  let pid = Int32(fields[0]),
                  let bytes = bytes(fromTopValue: fields[1])
            else { return nil }
            return (pid, bytes)
        }
        return Dictionary(pairs, uniquingKeysWith: { first, _ in first })
    }

    /// Parses a value like `5036M`, `6880K`, `1.2G`, `512B`, or `20M+`.
    public static func bytes(fromTopValue raw: Substring) -> UInt64? {
        let value = raw.trimmingCharacters(in: CharacterSet(charactersIn: "+-"))
        guard let unit = value.last else { return nil }
        let multiplier: Double? = switch unit {
        case "B": 1
        case "K": 1_024
        case "M": 1_048_576
        case "G": 1_073_741_824
        case "T": 1_099_511_627_776
        default: nil
        }
        guard let multiplier, let number = Double(value.dropLast()), number >= 0 else { return nil }
        return UInt64(number * multiplier)
    }
}

// MARK: - Display

public enum Display {
    /// "4.9GB", "512MB", "0MB".
    public static func format(bytes: UInt64) -> String {
        let gib = Double(bytes) / Double(1 << 30)
        return gib >= 1
            ? String(format: "%.1fGB", gib)
            : "\(bytes >> 20)MB"
    }

    /// The menu bar title. `nil` total means the process isn't running.
    public static func title(totalBytes: UInt64?) -> String {
        let value = totalBytes.map(format(bytes:)) ?? "not running"
        return "\(Target.displayName): \(value)"
    }
}

// MARK: - Auto-kill

public enum AutoKill {
    /// Choices offered in the menu, in whole gigabytes.
    public static let thresholdOptionsGB = [1, 2, 3, 4, 6, 8, 12]

    /// After an auto-kill is cancelled (admin prompt dismissed) or fails,
    /// wait this long before trying again, so we don't re-prompt every poll.
    public static let snoozeAfterFailure: TimeInterval = 60 * 60

    public static func thresholdBytes(gigabytes: Int) -> UInt64 {
        UInt64(gigabytes) << 30
    }

    /// `thresholdGB` of nil means auto-kill is off.
    public static func shouldKill(
        totalBytes: UInt64?,
        thresholdGB: Int?,
        now: Date,
        snoozedUntil: Date?
    ) -> Bool {
        guard let totalBytes, let thresholdGB, thresholdGB > 0 else { return false }
        let snoozed = snoozedUntil.map { now < $0 } ?? false
        return !snoozed && totalBytes >= thresholdBytes(gigabytes: thresholdGB)
    }

    public static func menuLabel(thresholdGB: Int?) -> String {
        "Auto-kill: " + (thresholdGB.map { "above \($0)GB" } ?? "Off")
    }
}

// MARK: - Killing

/// Killing needs root, since the process belongs to `_modelmanagerd`.
public enum Kill {
    public static let pkillPath = "/usr/bin/pkill"

    /// Matches on the full executable path, so it only ever hits this service.
    public static let pkillArguments = ["-9", "-f", Target.executablePath]

    /// Shell command for the admin-prompt path. pkill exits 1 when nothing
    /// matched (e.g. the process already died), which isn't a failure here.
    public static var shellCommand: String {
        ([pkillPath] + pkillArguments).map(shellQuote).joined(separator: " ") + " || true"
    }

    /// AppleScript that runs `shellCommand` as root behind the standard
    /// macOS administrator authorization dialog.
    public static var appleScript: String {
        let escaped = shellCommand
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "\"", with: "\\\"")
        return "do shell script \"\(escaped)\" with administrator privileges"
    }

    static func shellQuote(_ s: String) -> String {
        "'" + s.replacingOccurrences(of: "'", with: "'\\''") + "'"
    }
}
