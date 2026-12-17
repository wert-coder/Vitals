import AppKit
import SwiftUI

/// Debug-only visual verification: renders the popover with live sampled data
/// (plus a synthetic history so the sparklines are populated) to a PNG.
enum Render {
    @MainActor
    static func run() {
        let path = CommandLine.arguments.count > 2 ? CommandLine.arguments[2] : "popover.png"
        let dark = CommandLine.arguments.contains("--dark")

        let cpu = CPUSampler()
        let memory = MemorySampler()
        let thermal = ThermalSampler()
        let network = NetworkSampler()
        let gpu = GPUSampler()
        let processes = ProcessSampler()

        _ = cpu.sample()
        _ = network.sample()
        _ = processes.sample()
        /* Long enough for the CPU and process samplers to take a real
           second delta instead of returning their empty first cache. */
        Thread.sleep(forTimeInterval: 2.0)

        let processSample = processes.sample()
        let snapshot = MetricsSnapshot(
            cpu: cpu.sample(),
            memory: memory.sample(),
            thermal: thermal.sample(),
            network: network.sample(),
            gpu: gpu.sample(),
            topCPU: processSample.cpu,
            topMemory: processSample.memory
        )

        var state = MetricsState()
        state.snapshot = snapshot
        state.uptime = ProcessInfo.processInfo.systemUptime
        state.history = syntheticHistory(for: snapshot)

        let settings = SettingsStore()
        settings.networkScope = .live
        /* Inactive draws the deterministic mid-beat frame instead of running
           the timeline, so snapshots always show the spike. */
        let heartbeat = HeartbeatState()
        var revision = 0

        func popoverView() -> PopoverView {
            revision += 1
            return PopoverView(
                state: state,
                settings: settings,
                processMode: .cpu,
                revision: revision,
                heartbeat: heartbeat,
                onProcessModeChange: { _ in },
                onSettings: {},
                onQuit: {}
            )
        }

        let popover = popoverView()
            .background(Color(nsColor: .windowBackgroundColor))
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))

        save(popover, to: path, scale: 2)

        let settingsView = SettingsView(
            settings: settings,
            loginError: nil,
            revision: 0,
            heartbeat: heartbeat
        )
        .background(Color(nsColor: .windowBackgroundColor))

        let directory = (path as NSString).deletingLastPathComponent

        NSApplication.shared.setActivationPolicy(.accessory)
        hostSnapshot(
            popoverView().background(Color(nsColor: .windowBackgroundColor)),
            size: CGSize(width: Theme.width, height: Theme.height),
            dark: dark,
            to: directory + "/popover-hosted.png"
        )

        settings.networkScope = .today
        hostSnapshot(
            popoverView().background(Color(nsColor: .windowBackgroundColor)),
            size: CGSize(width: Theme.width, height: Theme.height),
            dark: dark,
            to: directory + "/popover-today-hosted.png"
        )
        settings.networkScope = .live

        hostSnapshot(
            PopoverView(
                state: state,
                settings: settings,
                processMode: .memory,
                revision: revision + 1,
                heartbeat: heartbeat,
                onProcessModeChange: { _ in },
                onSettings: {},
                onQuit: {}
            )
            .background(Color(nsColor: .windowBackgroundColor)),
            size: CGSize(width: Theme.width, height: Theme.height),
            dark: dark,
            to: directory + "/popover-memory-hosted.png"
        )

        hostSnapshot(
            settingsView,
            size: CGSize(width: 420, height: 356),
            dark: dark,
            to: directory + "/settings.png"
        )
    }

    @MainActor
    private static func hostSnapshot<V: View>(_ view: V, size: CGSize, dark: Bool = false, to path: String) {
        let window = NSWindow(
            contentRect: NSRect(origin: .zero, size: size),
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        window.isReleasedWhenClosed = false
        window.appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
        window.backgroundColor = .windowBackgroundColor

        let hosting = NSHostingView(rootView: view.frame(width: size.width, height: size.height))
        hosting.frame = NSRect(origin: .zero, size: size)
        window.contentView = hosting
        window.setFrameOrigin(NSPoint(x: -4000, y: -4000))
        window.orderFrontRegardless()

        hosting.layoutSubtreeIfNeeded()
        hosting.displayIfNeeded()
        RunLoop.current.run(until: Date().addingTimeInterval(0.5))
        hosting.layoutSubtreeIfNeeded()
        hosting.display()

        guard let bitmap = hosting.bitmapImageRepForCachingDisplay(in: hosting.bounds) else {
            fputs("Could not allocate bitmap\n", stderr)
            return
        }
        hosting.cacheDisplay(in: hosting.bounds, to: bitmap)
        if let png = bitmap.representation(using: .png, properties: [:]) {
            try? png.write(to: URL(fileURLWithPath: path))
            print("Wrote \(path)")
        }
        window.orderOut(nil)
    }

    private static func syntheticHistory(for snapshot: MetricsSnapshot) -> MetricsHistory {
        var history = MetricsHistory()
        let count = 60

        var cpuValues: [Double] = []
        var downValues: [Double] = []
        var upValues: [Double] = []
        var memoryValues: [Double] = []

        for index in 0..<count {
            let t = Double(index) / Double(count - 1)
            let wobble = sin(t * .pi * 5.1) * 0.09 + sin(t * .pi * 13.7) * 0.04
            let baseCPU = 0.18 + 0.2 * t
            cpuValues.append(min(1, max(0.02, snapshot.cpu.total + wobble + (baseCPU - 0.28) * (1 - t))))
            memoryValues.append(min(1, max(0, snapshot.memory.usageFraction - 0.06 + 0.06 * t)))

            let downPeak = max(snapshot.network.downBytesPerSecond, 1_500_000)
            let upPeak = max(snapshot.network.upBytesPerSecond, 180_000)
            let pulse = max(0, sin(t * .pi * 3.2))
            downValues.append(downPeak * (0.15 + 0.85 * pulse) * (0.85 + 0.3 * sin(t * .pi * 17)))
            upValues.append(upPeak * (0.1 + 0.7 * max(0, sin(t * .pi * 4.1 + 0.6))) * (0.8 + 0.2 * cos(t * .pi * 9)))
        }

        cpuValues[cpuValues.count - 1] = snapshot.cpu.total
        memoryValues[memoryValues.count - 1] = snapshot.memory.usageFraction
        downValues[downValues.count - 1] = snapshot.network.downBytesPerSecond
        upValues[upValues.count - 1] = snapshot.network.upBytesPerSecond

        history.cpu = cpuValues
        history.memory = memoryValues
        history.netDown = downValues
        history.netUp = upValues
        if let temp = snapshot.thermal.cpuTemp {
            history.temp = Array(repeating: temp, count: count)
        }
        return history
    }

    @MainActor
    private static func save<V: View>(_ view: V, to path: String, scale: CGFloat) {
        let renderer = ImageRenderer(content: view)
        renderer.scale = scale
        guard let image = renderer.nsImage,
              let tiff = image.tiffRepresentation,
              let bitmap = NSBitmapImageRep(data: tiff),
              let png = bitmap.representation(using: .png, properties: [:]) else {
            fputs("Could not render view\n", stderr)
            exit(1)
        }
        do {
            try png.write(to: URL(fileURLWithPath: path))
            print("Wrote \(path)")
        } catch {
            fputs("Could not write \(path): \(error)\n", stderr)
            exit(1)
        }
    }
}
