import Foundation
import Testing
@testable import AssassinCore

@Suite struct TopParsing {
    @Test func parsesUnits() {
        #expect(Top.bytes(fromTopValue: "512B") == 512)
        #expect(Top.bytes(fromTopValue: "6880K") == 6880 * 1024)
        #expect(Top.bytes(fromTopValue: "5036M") == 5036 * 1024 * 1024)
        #expect(Top.bytes(fromTopValue: "1.5G") == 1536 * 1024 * 1024)
        #expect(Top.bytes(fromTopValue: "20M+") == 20 * 1024 * 1024)
        #expect(Top.bytes(fromTopValue: "20M-") == 20 * 1024 * 1024)
    }

    @Test func rejectsGarbage() {
        #expect(Top.bytes(fromTopValue: "") == nil)
        #expect(Top.bytes(fromTopValue: "M") == nil)
        #expect(Top.bytes(fromTopValue: "12X") == nil)
        #expect(Top.bytes(fromTopValue: "MEM") == nil)
    }

    @Test func parsesRealOutput() {
        let output = """
        Processes: 591 total, 6 running, 1 stuck, 584 sleeping, 3491 threads
        2026/12/10 15:57:41
        Load Avg: 7.96, 6.64, 5.19
        PhysMem: 15G used (2493M wired, 6113M compressor), 166M unused.

        PID    MEM
        56537  5036M
        2428   20M+
        """
        #expect(Top.parseMemory(output) == [56537: 5036 << 20, 2428: 20 << 20])
    }

    @Test func emptyWhenNoHeader() {
        #expect(Top.parseMemory("PhysMem: 15G used") == [:])
    }

    @Test func arguments() {
        #expect(Top.arguments(pids: [1, 2]) == ["-l", "1", "-pid", "1", "-pid", "2", "-stats", "pid,mem"])
    }
}

@Suite struct Formatting {
    @Test func gigabytes() {
        #expect(Display.format(bytes: 5036 << 20) == "4.9GB")
        #expect(Display.format(bytes: 10 << 30) == "10.0GB")
    }

    @Test func megabytes() {
        #expect(Display.format(bytes: 20 << 20) == "20MB")
        #expect(Display.format(bytes: 0) == "0MB")
    }

    @Test func title() {
        #expect(Display.title(totalBytes: 5036 << 20) == "Inference Provider: 4.9GB")
        #expect(Display.title(totalBytes: nil) == "Inference Provider: not running")
    }
}

@Suite struct AutoKilling {
    let now = Date(timeIntervalSince1970: 1_000_000)

    @Test func killsAtOrAboveThreshold() {
        #expect(AutoKill.shouldKill(totalBytes: 4 << 30, thresholdGB: 4, now: now, snoozedUntil: nil))
        #expect(AutoKill.shouldKill(totalBytes: 5 << 30, thresholdGB: 4, now: now, snoozedUntil: nil))
        #expect(!AutoKill.shouldKill(totalBytes: (4 << 30) - 1, thresholdGB: 4, now: now, snoozedUntil: nil))
    }

    @Test func offOrNotRunning() {
        #expect(!AutoKill.shouldKill(totalBytes: 10 << 30, thresholdGB: nil, now: now, snoozedUntil: nil))
        #expect(!AutoKill.shouldKill(totalBytes: 10 << 30, thresholdGB: 0, now: now, snoozedUntil: nil))
        #expect(!AutoKill.shouldKill(totalBytes: nil, thresholdGB: 4, now: now, snoozedUntil: nil))
    }

    @Test func respectsSnooze() {
        let later = now.addingTimeInterval(60)
        #expect(!AutoKill.shouldKill(totalBytes: 10 << 30, thresholdGB: 4, now: now, snoozedUntil: later))
        #expect(AutoKill.shouldKill(totalBytes: 10 << 30, thresholdGB: 4, now: later, snoozedUntil: later))
    }

    @Test func labels() {
        #expect(AutoKill.menuLabel(thresholdGB: nil) == "Auto-kill: Off")
        #expect(AutoKill.menuLabel(thresholdGB: 4) == "Auto-kill: above 4GB")
    }
}

@Suite struct Killing {
    @Test func appleScript() {
        #expect(Kill.appleScript == #"do shell script "'/usr/bin/pkill' '-9' '-f' '/System/Library/ExtensionKit/Extensions/TGOnDeviceInferenceProviderService.appex/Contents/MacOS/TGOnDeviceInferenceProviderService' || true" with administrator privileges"#)
    }

    @Test func quoting() {
        #expect(Kill.shellQuote("it's") == #"'it'\''s'"#)
    }
}
