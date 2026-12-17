<div align="center">

# Vitals

**A quiet, native system monitor for the macOS menu bar.**  
CPU, memory, temperature, network, and top processes in one compact popover.

[![macOS 14+](https://img.shields.io/badge/macOS-14%2B-1f2328?style=flat-square&logo=apple&logoColor=white)](#requirements)
[![Swift 5.9+](https://img.shields.io/badge/Swift-5.9%2B-F05138?style=flat-square&logo=swift&logoColor=white)](#build--develop)
[![Apple Silicon](https://img.shields.io/badge/Apple%20Silicon-arm64-555555?style=flat-square)](#requirements)
[![Local only](https://img.shields.io/badge/privacy-local--only-2ea44f?style=flat-square)](#privacy)

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/popover-dark.png">
  <img src="docs/popover.png" width="330" alt="Vitals popover showing CPU, memory, temperature, network and top processes">
</picture>

</div>

Vitals lives in the menu bar and stays out of the way. A live ECG sweep and a fixed-width CPU readout sit in the status bar; one click opens a compact panel with the numbers that matter. No Dock icon, no Electron shell, no privileged helper, no analytics.

## Highlights

- **Animated menu bar readout** — a small ECG sweep beside the live CPU percentage and optional CPU temperature. Fixed-width slots stop the menu bar from jittering as digits change.
- **CPU & memory** — total load, GPU utilization, a 60-sample sparkline, memory breakdown by App / Wired / Compressed / Cache, swap, and kernel pressure.
- **Temperature & fan** — CPU and GPU die temperatures from AppleSMC, thermal state, and fan speed. Apple Silicon fans often stop completely when cool, so a stopped fan reads **Idle**.
- **Network** — switch between **Live** rates, **Today's** total, and the **Session** total, with a dual sparkline.
- **Top processes** — the three busiest processes by CPU or memory, with app icons and relative usage bars.
- **Native by design** — AppKit `NSStatusItem` + `NSPopover` hosting SwiftUI. On macOS 26 the cards use native clear Liquid Glass and the panel eases in with a soft scale-and-fade; older releases get a matching translucent fallback.

<p align="center">
  <img src="docs/menubar.png" width="212" alt="Vitals menu bar readout: animated ECG sweep, CPU percentage and temperature">
  <br>
  <sub>Menu bar readout — animated ECG, live CPU, and temperature.</sub>
</p>

## Screenshots

<p align="center">
  <img src="docs/network-today.png" width="270" alt="Vitals network Today totals">
  &nbsp;&nbsp;
  <img src="docs/settings.png" width="320" alt="Vitals settings window">
</p>

## Requirements

- Apple Silicon Mac (arm64)
- macOS 14 Sonoma or later
- Swift 5.9+ toolchain; Command Line Tools are enough (full Xcode is not required)

## Install

```sh
git clone https://github.com/wert-coder/Vitals.git
cd Vitals
./scripts/build-app.sh
ditto build/Vitals.app /Applications/Vitals.app
open /Applications/Vitals.app
```

The app is ad-hoc signed. On another Mac, the first launch may need **System Settings › Privacy & Security › Open Anyway**.

## Usage

- **Left-click** the menu bar readout to open or close the popover.
- **Right-click** for Open Vitals, Settings…, About Vitals, Launch at Login, and Quit Vitals.
- Use the **Live / Today / Session** switch for network scope and **CPU / Memory** for process ranking.
- The **gear** opens Settings: menu bar display, temperature unit, refresh rate, GPU toggle, and Launch at login. The **power** button quits Vitals.
- Launching Vitals again brings the running instance forward; only one copy runs at a time.

## Build & develop

```sh
swift build                          # debug build
swift build -c release               # optimized build
./scripts/build-app.sh               # release .app bundle (ad-hoc signed)
./scripts/build-app.sh --universal   # arm64 + x86_64
```

```sh
.build/release/Vitals --probe        # print one live sample of every metric
.build/release/Vitals --render /tmp/vitals.png
open build/Vitals.app --args --open-popover
open build/Vitals.app --args --open-settings
```

`--render` writes the popover, menu bar, and Settings snapshots as PNGs, including AppKit-hosted snapshots that capture native controls.

## How it works

| Area | Source |
| --- | --- |
| UI shell | AppKit `NSStatusItem` + `NSPopover` hosting SwiftUI. The menu bar ECG and the popover header both use Core Animation; the menu bar sweep runs on the compositor and the popover sweep stops when the window closes. |
| CPU / memory | `host_processor_info`, `host_statistics64`, `vm.swapusage`, and the kernel memory-pressure level. |
| Temperature | AppleSMC die sensors discovered by key enumeration (`Tp`/`Te` CPU clusters, `Tg`/`Th1`/`Ts1` GPU, `TCM` SoC), with IOHID temperature sensors as fallback. Auxiliary SMC probes are ignored when the real per-cluster sensors are present. |
| Fans | AppleSMC `FNum` and `F<n>Ac`; a stopped fan is shown as Idle. |
| Network | Per-interface `getifaddrs` counters with 32-bit wrap handling; Today totals are stored locally per calendar day. |
| GPU / processes | `IOAccelerator` statistics and `proc_listallpids` / `proc_pid_rusage`. |

Sampling runs on a serial utility queue and pauses when the system or display sleeps. A single-instance lock in Application Support ensures a second launch simply asks the running copy to show itself.

## Privacy

Vitals is local-only. It does not make network requests, phone home, or include analytics. Today's network totals and preferences live in `UserDefaults` under `com.vitals.menubar`. No privileged helper is installed.

<details>
<summary><strong>Project layout</strong></summary>

```
Package.swift
Resources/
  Info.plist
  icon-1024.png          (generated on first build)
  AppIcon.icns           (generated on first build)
Sources/
  CSensors/              C shim: SMC / IOHID sensors + fans
  Vitals/
    App/                 AppDelegate, status item, popover, settings window
    Metrics/             Samplers, models, formatters, metrics engine
    Settings/            SettingsStore + SettingsView
    UI/                  Theme, glass surfaces, components, PopoverView
    main.swift           Entry point + single-instance guard
    Probe.swift          --probe diagnostics
    Render.swift         --render visual snapshots
scripts/
  build-app.sh           Release build + .app bundle + ad-hoc codesign
  make-icon.swift        Renders the 1024 px app icon
docs/                    Screenshots used in this README
```

</details>

## Notes

- Sensor availability varies by Apple Silicon generation; missing readings show as `—` rather than guessing.
- Memory pressure "Warning" is common on 8 GB machines under load; it reflects the kernel's pressure level, not an app error.
- Today's network totals only include traffic seen while Vitals is running.

## Uninstall

1. Quit Vitals from its menu or the popover.
2. Turn off **Launch at login** first if it is enabled, then delete `Vitals.app` from `/Applications`.
3. Optionally remove its preferences:

   ```sh
   defaults delete com.vitals.menubar
   ```
