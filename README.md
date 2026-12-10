# Inference Provider Assassin

A menu bar utility that shows the memory footprint of macOS's
`TGOnDeviceInferenceProviderService` (the Apple Intelligence on-device model
host, whose memory use can grow to many GB over a day or two) and lets you
kill it in one click. The system relaunches it on demand.

The menu bar shows e.g. `Inference Provider: 4.9GB`. The menu has:

- **Kill TGOnDeviceInferenceProviderService**
- **Auto-kill** — Off, or kill automatically once usage goes above 1–12GB
- **Launch at Login**
- **Quit**

Requires macOS 15+ and Swift 6 (Xcode or the command line tools).

## Usage

```sh
./scripts/install.sh                    # build, install to ~/Applications, launch
./scripts/install-passwordless-kill.sh  # optional: skip the admin prompt when killing
swift test                              # run unit tests
```

## How it works

- **Finding the process:** `proc_pidpath` over all pids, matched by executable path.
- **Memory:** the service runs as `_modelmanagerd`, so `proc_pid_rusage` is
  denied. `/usr/bin/top` is setuid root, and its MEM column matches
  Activity Monitor's "Memory" figure, so we shell out to it every 10s. The
  menu bar shows the total across instances.
- **Killing:** needs root. If the sudoers rule from
  `install-passwordless-kill.sh` is present (`sudo -n -l` succeeds) it uses
  that; otherwise it runs `pkill -9 -f <path>` via `osascript ... with
  administrator privileges`, which shows the standard admin prompt.
- **Auto-kill:** checked after every sample. Works best with the passwordless
  rule installed; without it, each auto-kill shows the admin prompt, and
  dismissing the prompt pauses auto-kill for an hour.

`Sources/AssassinCore` holds the pure logic (parsing, formatting, command
construction) and its tests; `Sources/InferenceProviderAssassin` is the
SwiftUI `MenuBarExtra` app and the side-effecting code.
