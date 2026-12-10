# Inference Provider Assassin

A menu bar utility that shows the memory footprint of macOS's
`TGOnDeviceInferenceProviderService` (the Apple Intelligence on-device model
host, which leaks memory) and lets you kill it in one click. The system
relaunches it on demand.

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

`Sources/AssassinCore` holds the pure logic (parsing, formatting, command
construction) and its tests; `Sources/InferenceProviderAssassin` is the
SwiftUI `MenuBarExtra` app and the side-effecting code.
