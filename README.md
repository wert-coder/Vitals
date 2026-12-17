# Vitals

A lightweight, native macOS menu bar system monitor for Apple Silicon. CPU, memory, temperature, network, and top processes at a glance, in a compact frosted-glass popover that feels at home on macOS.

![Vitals popover](docs/popover.png)

## Features

- **Menu bar readout** — status icon plus live CPU load and temperature, with fixed-width slots and monospaced digits so the menu bar never jitters. Modes: icon + CPU + temperature, icon + CPU, or icon only.
- **CPU** — total utilization and a short rolling history sparkline, with GPU utilization alongside.
- **Memory** — used and total memory, a breakdown bar for app, wired, compressed, and cached memory, swap usage, and the kernel's memory-pressure level.
- **Temperature** — CPU, GPU, and fan speed, plus the system thermal state.
- **Network** — switch between:
  - **Live** — current download/upload rates with a dual sparkline.
  - **Today** — total downloaded and uploaded for the current calendar day. Persists across restarts and resets at midnight; counts traffic while Vitals is running.
  - **Session** — total downloaded and uploaded since Vitals launched.

  ![Network today](docs/network-today.png)

- **Top Processes** — the top 4 processes by CPU or by memory, with app icons and relative usage bars.
- **Settings** — menu bar mode, Celsius/Fahrenheit, refresh interval (1 s, 2 s, 5 s), GPU toggle, and Launch at login.

Everything runs locally. Vitals makes no network requests, includes no analytics, and needs no privileged helper.

## Usage

- **Left-click** the menu bar readout to open or close the popover.
- **Right-click** (or Control-click) it for the menu: Open Vitals, Settings…, About Vitals, Launch at login, Quit Vitals.
- Use the **segmented controls** in the popover to switch the network scope (Live / Today / Session) and process ranking (CPU / Memory).
- The **gear button** opens Settings.

### Menu bar modes

| Mode | Example |
| --- | --- |
| Icon, CPU & Temperature (default) | icon `75% · 50°` |
| Icon & CPU | icon `75%` |
| Icon Only | icon |

## Settings

![Vitals settings](docs/settings.png)

- **Refresh** controls how often metrics are sampled; the popover's sparklines always cover the last 60 samples.
- **Launch at login** uses `SMAppService.mainApp`. It works best when `Vitals.app` lives in `/Applications`; macOS may ask you to approve it in System Settings › General › Login Items & Extensions.

## Requirements

- Apple Silicon Mac (temperature sensors use Apple Silicon–specific IOHID services; Intel Macs built via `--universal` still get CPU, memory, network, GPU, and process metrics)
- macOS 14 Sonoma or later
- Swift 5.9+ toolchain — Command Line Tools are sufficient; full Xcode is not required

## Build

```sh
./scripts/build-app.sh
open build/Vitals.app
```

The script builds an optimized release binary, generates the app icon, assembles `build/Vitals.app`, ad-hoc signs it, and verifies the signature.

Universal binary (arm64 + x86_64):

```sh
./scripts/build-app.sh --universal
```

## Install

```sh
./scripts/build-app.sh
ditto build/Vitals.app /Applications/Vitals.app
open /Applications/Vitals.app
```

Vitals is ad-hoc signed, so the first launch on another Mac may need approval under System Settings › Privacy & Security › Open Anyway.

## How it works

- **UI shell** — AppKit `NSStatusItem` + `NSPopover` hosting SwiftUI views via `NSHostingController`. No `MenuBarExtra` and no SwiftUI macros, so it builds with Command Line Tools alone. Tiles are `.ultraThinMaterial` cards with soft specular borders.
- **CPU** — `host_processor_info` per-core tick deltas, averaged for the total.
- **Memory** — `host_statistics64`, `sysctlbyname("vm.swapusage")`, and `kern.memorystatus_vm_pressure_level`.
- **Temperature** — private `IOHIDEventSystemClient` functions resolved with `dlsym` (usage page `0xFF00`, usage `5`). Sensor names are classified into CPU P/E clusters, GPU, SoC, and battery.
- **Fans** — `AppleSMC` via `IOConnectCallStructMethod` (`FNum`, `F<n>Ac`), decoding little-endian `flt ` values.
- **Network** — per-interface `getifaddrs` counters, tracked individually so 32-bit wraps and reconnects are handled. Today's totals are saved to `UserDefaults` and keyed by calendar day; session totals live in memory.
- **GPU / processes** — `IOAccelerator` statistics, and `proc_listallpids` + `proc_pid_rusage`.
- **Sampling** — a serial `DispatchSourceTimer` on a utility queue; sampling pauses when the system or displays sleep and resumes on wake.

## Project layout

```
Package.swift
Resources/
  Info.plist
  icon-1024.png          (generated on first build)
  AppIcon.icns           (generated on first build)
Sources/
  CSensors/              C shim: IOHID temperature sensors + AppleSMC fans
  Vitals/
    App/                 AppDelegate, status item, popover, settings window
    Metrics/             Samplers, models, formatters, metrics engine
    Settings/            SettingsStore + SettingsView
    UI/                  Theme, reusable components, PopoverView
    main.swift           Entry point
    Probe.swift          --probe diagnostics
    Render.swift         --render visual snapshots
scripts/
  build-app.sh           Release build + .app bundle + ad-hoc codesign
  make-icon.swift        Renders the 1024 px app icon
docs/                    Screenshots used in this README
```

## Development

```sh
swift build                      # debug build
swift build -c release           # optimized build
.build/release/Vitals --probe    # print one live sample of all metrics
.build/release/Vitals --render /tmp/vitals.png
```

- `--probe` prints a single live reading of every sampler, then exits.
- `--render <dir>` renders the popover (Live, Today, and memory-ranking variants) and the settings window as PNGs — including AppKit-hosted snapshots that capture native controls — without taking over the screen.
- `open build/Vitals.app --args --open-popover` opens the popover shortly after launch.
- `open build/Vitals.app --args --open-settings` opens the Settings window shortly after launch.

The debug helpers in `Render.swift` use synthetic history so the sparklines are populated in screenshots.

## Notes

- Sensor availability varies by Apple Silicon generation. Missing readings show as `—` rather than guessing.
- Memory pressure "Warning" is common on 8 GB machines under load; it reflects the kernel's pressure level, not an app error.
- Today's network totals only include traffic seen while Vitals is running, and are stored locally in `UserDefaults` under `com.vitals.menubar`.

## Uninstall

1. Quit Vitals from its menu or the popover.
2. Turn off **Launch at login** first if it is enabled, then delete `Vitals.app` from `/Applications`.
3. Optionally remove its preferences:

   ```sh
   defaults delete com.vitals.menubar
   ```
