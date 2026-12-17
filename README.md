# Vitals

A tiny, native macOS menu bar monitor — CPU, memory, temperature, network, and top processes in one compact popover.

<p align="center">
  <img src="docs/popover.png" width="300" alt="Vitals popover showing CPU, memory, temperature, network and top processes">
</p>

<p align="center">
  <sub>AppKit + SwiftUI · Apple Silicon · macOS 14+ · no Electron, no analytics, no privileged helper</sub>
</p>

## Highlights

- **Compact menu bar readout** — icon plus live CPU and temperature (or CPU only, or icon only), with fixed-width digits so the menu bar never jitters.
- **CPU & memory** — usage with a short history sparkline, GPU utilization, memory breakdown, swap, and kernel pressure at a glance.
- **Temperature & fan** — CPU and GPU die temperatures, thermal state, and fan speed. Apple Silicon fans often stop completely when cool, so a stopped fan reads **Idle**.
- **Network** — switch between **Live** rates, **Today's** persisted total, and the **Session** total.
- **Top processes** — top four processes by CPU or memory, with app icons and relative usage bars.

## Install

Requires an Apple Silicon Mac, macOS 14 Sonoma or later, and a Swift 5.9+ toolchain (Command Line Tools are enough; full Xcode is not required).

```sh
git clone https://github.com/wert-coder/Vitals.git
cd Vitals
./scripts/build-app.sh
ditto build/Vitals.app /Applications/Vitals.app
open /Applications/Vitals.app
```

The app is ad-hoc signed, so the first launch on another Mac may need **System Settings › Privacy & Security › Open Anyway**.

## Usage

- **Left-click** the menu bar readout to open or close the popover.
- **Right-click** for Open Vitals, Settings…, About Vitals, Launch at Login, and Quit Vitals.
- Use the **Live / Today / Session** switch for network scope and **CPU / Memory** for process ranking.
- The **gear** opens Settings: menu bar display, Celsius/Fahrenheit, refresh rate, GPU toggle, and Launch at login.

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

`--render` writes popover (Live, Today, memory ranking) and settings snapshots as PNGs, including AppKit-hosted snapshots that capture native controls.

## How it works

| Area | Source |
| --- | --- |
| UI shell | AppKit `NSStatusItem` + `NSPopover` hosting SwiftUI; solid cards with hairline borders, no blur or specular effects. The header ECG is a small Core Animation sweep that pauses when its window is closed. |
| CPU / memory | `host_processor_info`, `host_statistics64`, `vm.swapusage`, and the kernel memory-pressure level. |
| Temperature | AppleSMC die sensors discovered by key enumeration (`Tp`/`Te` CPU clusters, `Tg`/`Th1`/`Ts1` GPU, `TCM` SoC), with IOHID temperature sensors as fallback. |
| Fans | AppleSMC `FNum` and `F<n>Ac`; a stopped fan is shown as Idle. |
| Network | Per-interface `getifaddrs` counters with 32-bit wrap handling; Today totals are stored locally per calendar day. |
| GPU / processes | `IOAccelerator` statistics and `proc_listallpids` / `proc_pid_rusage`. |

Sampling runs on a serial utility queue and pauses when the system or display sleeps.

<details>
<summary><strong>More screenshots</strong></summary>
<p align="center">
  <img src="docs/network-today.png" width="280" alt="Vitals network Today totals">
  &nbsp;&nbsp;
  <img src="docs/settings.png" width="320" alt="Vitals settings window">
</p>
</details>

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
    UI/                  Theme, reusable components, PopoverView
    main.swift           Entry point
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
- Today's network totals only include traffic seen while Vitals is running, and are stored locally in `UserDefaults` under `com.vitals.menubar`.

## Uninstall

1. Quit Vitals from its menu or the popover.
2. Turn off **Launch at login** first if it is enabled, then delete `Vitals.app` from `/Applications`.
3. Optionally remove its preferences:

   ```sh
   defaults delete com.vitals.menubar
   ```
