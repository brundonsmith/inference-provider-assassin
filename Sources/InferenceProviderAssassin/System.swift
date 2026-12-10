import AssassinCore
import Darwin
import Foundation

/// Side-effectful helpers: process discovery and running commands.
enum System {
    struct CommandResult: Sendable {
        let status: Int32
        let stdout: String
        let stderr: String
    }

    /// Runs an executable off the main thread and collects its output.
    static func run(_ path: String, _ arguments: [String]) async throws -> CommandResult {
        try await withCheckedThrowingContinuation { continuation in
            DispatchQueue.global(qos: .utility).async {
                let process = Process()
                process.executableURL = URL(fileURLWithPath: path)
                process.arguments = arguments
                let out = Pipe()
                let err = Pipe()
                process.standardOutput = out
                process.standardError = err
                do {
                    try process.run()
                } catch {
                    continuation.resume(throwing: error)
                    return
                }
                let stdout = out.fileHandleForReading.readDataToEndOfFile()
                let stderr = err.fileHandleForReading.readDataToEndOfFile()
                process.waitUntilExit()
                continuation.resume(returning: CommandResult(
                    status: process.terminationStatus,
                    stdout: String(decoding: stdout, as: UTF8.self),
                    stderr: String(decoding: stderr, as: UTF8.self)
                ))
            }
        }
    }

    /// PIDs of every running process whose executable is at `executablePath`.
    /// `proc_pidpath` works for other users' processes without privileges.
    static func pids(executablePath: String) -> [Int32] {
        let estimate = proc_listallpids(nil, 0)
        guard estimate > 0 else { return [] }
        var buffer = [Int32](repeating: 0, count: Int(estimate) + 64)
        let count = buffer.withUnsafeMutableBufferPointer {
            proc_listallpids($0.baseAddress, Int32($0.count * MemoryLayout<Int32>.size))
        }
        return buffer.prefix(Int(max(count, 0))).filter { path(of: $0) == executablePath }
    }

    private static func path(of pid: Int32) -> String? {
        var buffer = [CChar](repeating: 0, count: 4 * Int(MAXPATHLEN))
        let length = proc_pidpath(pid, &buffer, UInt32(buffer.count))
        guard length > 0 else { return nil }
        return String(decoding: buffer.prefix(Int(length)).map { UInt8(bitPattern: $0) }, as: UTF8.self)
    }

    /// Total memory footprint across all instances, or nil if none are running.
    static func sampleTarget() async throws -> (bytes: UInt64, count: Int)? {
        let pids = pids(executablePath: Target.executablePath)
        guard !pids.isEmpty else { return nil }
        let result = try await run(Top.path, Top.arguments(pids: pids))
        let memory = Top.parseMemory(result.stdout)
        // A pid can exit between discovery and `top`; only count what top saw.
        guard !memory.isEmpty else { return nil }
        return (memory.values.reduce(0, +), memory.count)
    }

    enum KillOutcome {
        case killed
        case cancelled
        case failed(String)
    }

    /// Uses passwordless sudo if `scripts/install-passwordless-kill.sh` has
    /// been run; otherwise falls back to the macOS admin authorization prompt.
    static func killTarget() async -> KillOutcome {
        do {
            let sudoCommand = [Kill.pkillPath] + Kill.pkillArguments
            let allowed = try await run("/usr/bin/sudo", ["-n", "-l"] + sudoCommand)
            if allowed.status == 0 {
                let result = try await run("/usr/bin/sudo", ["-n"] + sudoCommand)
                // pkill: 0 = killed something, 1 = nothing matched.
                return result.status <= 1 ? .killed : .failed(result.stderr)
            }
            let result = try await run("/usr/bin/osascript", ["-e", Kill.appleScript])
            switch result.status {
            case 0: return .killed
            case _ where result.stderr.contains("-128"): return .cancelled
            default: return .failed(result.stderr)
            }
        } catch {
            return .failed(error.localizedDescription)
        }
    }
}
