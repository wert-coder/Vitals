import AppKit
import SwiftUI

enum ProcessMode: String, CaseIterable, Identifiable {
    case cpu
    case memory

    var id: String { rawValue }
}

struct PopoverView: View {
    let state: MetricsState
    let settings: SettingsStore
    let processMode: ProcessMode
    let revision: Int
    let onProcessModeChange: (ProcessMode) -> Void
    let onSettings: () -> Void
    let onQuit: () -> Void

    var body: some View {
        let snapshot = state.snapshot

        VStack(spacing: Theme.gap) {
            header(state: state)
            cpuTile(snapshot: snapshot, history: state.history)
            memoryTile(memory: snapshot.memory)
            temperatureTile(thermal: snapshot.thermal)
            networkTile(network: snapshot.network, history: state.history)
            processesTile(snapshot: snapshot)
            footer
        }
        .padding(.horizontal, Theme.horizontalPadding)
        .padding(.top, Theme.topPadding)
        .padding(.bottom, Theme.bottomPadding)
        .frame(width: Theme.width, height: Theme.height, alignment: .top)
        .background(AmbientBackdrop())
    }

    /* MARK: - Header */

    private func header(state: MetricsState) -> some View {
        HStack(spacing: 9) {
            ZStack {
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [Theme.cpu, Theme.memory],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                Image(systemName: "waveform.path.ecg")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(.white)
            }
            .frame(width: 24, height: 24)

            VStack(alignment: .leading, spacing: 0) {
                Text("Vitals")
                    .font(.system(size: 13, weight: .semibold))
                Text("Up \(Fmt.uptime(state.uptime))")
                    .font(.system(size: 9.5))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Spacer(minLength: 8)

            Button(action: onSettings) {
                Image(systemName: "gearshape")
            }
            .buttonStyle(IconButtonStyle())
            .help("Settings")
        }
        .frame(height: 24)
    }

    /* MARK: - CPU */

    private func cpuTile(snapshot: MetricsSnapshot, history: MetricsHistory) -> some View {
        Tile(tint: Theme.cpu) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 5) {
                    Image(systemName: "cpu")
                        .font(.system(size: 9.5, weight: .semibold))
                        .foregroundStyle(Theme.cpu)
                        .frame(width: 12)
                    Text("CPU")
                        .font(.system(size: 10.5, weight: .medium))
                        .foregroundStyle(.secondary)
                    Spacer(minLength: 4)
                    if settings.showGPU, let gpu = snapshot.gpu {
                        Text("GPU \(Fmt.percent(gpu.utilization))")
                            .font(.system(size: 9, weight: .medium).monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                    Text("\(snapshot.cpu.perCore.count) cores")
                        .font(.system(size: 9))
                        .foregroundStyle(.tertiary)
                }

                HStack(alignment: .center, spacing: 12) {
                    Text(Fmt.percent(snapshot.cpu.total))
                        .font(.system(size: 24, weight: .semibold).monospacedDigit())
                        .contentTransition(.numericText())
                        .frame(minWidth: 58, alignment: .leading)

                    Sparkline(
                        values: history.cpu,
                        color: Theme.cpu,
                        range: 0...1,
                        lineWidth: 1.6,
                        grid: true,
                        endpoint: true
                    )
                    .frame(height: 28)
                }
            }
        }
    }

    /* MARK: - Memory */

    private func memoryTile(memory: MemoryMetrics) -> some View {
        Tile(tint: Theme.memory) {
            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 5) {
                    Image(systemName: "memorychip")
                        .font(.system(size: 9.5, weight: .semibold))
                        .foregroundStyle(Theme.memory)
                        .frame(width: 12)
                    Text("Memory")
                        .font(.system(size: 10.5, weight: .medium))
                        .foregroundStyle(.secondary)
                    Spacer(minLength: 4)
                    PressureBadge(pressure: memory.pressure)
                        .help("Kernel memory pressure: \(memory.pressure.label)")
                }

                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text(Fmt.bytes(memory.used))
                        .font(.system(size: 17, weight: .semibold).monospacedDigit())
                        .contentTransition(.numericText())
                    Text("of \(Fmt.bytes(memory.total))")
                        .font(.system(size: 9.5))
                        .foregroundStyle(.secondary)
                    Spacer(minLength: 4)
                    if memory.swapUsed > 0 {
                        Text("Swap \(Fmt.bytes(memory.swapUsed))")
                            .font(.system(size: 8.5).monospacedDigit())
                            .foregroundStyle(.tertiary)
                            .lineLimit(1)
                    }
                }

                MemoryBar(
                    app: Double(memory.app),
                    wired: Double(memory.wired),
                    compressed: Double(memory.compressed),
                    cached: Double(memory.cached),
                    free: Double(memory.free)
                )
                .frame(height: 6)

                HStack(spacing: 9) {
                    legend("App", Theme.memory, memory.app)
                    legend("Wired", Theme.wired, memory.wired)
                    legend("Comp", Theme.compressed, memory.compressed)
                    legend("Cache", Color(nsColor: .systemGray), memory.cached)
                }
            }
        }
    }

    private func legend(_ label: String, _ color: Color, _ value: UInt64) -> some View {
        HStack(spacing: 3) {
            Circle()
                .fill(color)
                .frame(width: 4.5, height: 4.5)
            Text(label)
                .foregroundStyle(.secondary)
            Text(Fmt.bytesShort(value))
                .monospacedDigit()
        }
        .font(.system(size: 8.5))
        .lineLimit(1)
    }

    /* MARK: - Temperature */

    private func temperatureTile(thermal: ThermalMetrics) -> some View {
        Tile(tint: Theme.temperature) {
            VStack(spacing: 6) {
                HStack(spacing: 5) {
                    Image(systemName: "thermometer.medium")
                        .font(.system(size: 9.5, weight: .semibold))
                        .foregroundStyle(Theme.temperature)
                        .frame(width: 12)
                    Text("Temperature")
                        .font(.system(size: 10.5, weight: .medium))
                        .foregroundStyle(.secondary)
                    Spacer(minLength: 4)
                    Text(thermalStateLabel(thermal.thermalState))
                        .font(.system(size: 9, weight: .medium))
                        .foregroundStyle(thermalStateColor(thermal.thermalState))
                }

                HStack(spacing: 0) {
                    tempColumn("CPU", thermal.cpuTemp)
                    Divider().frame(height: 26)
                    tempColumn("GPU", thermal.gpuTemp)
                    Divider().frame(height: 26)
                    fanColumn(thermal.fanRPMs)
                }
            }
        }
    }

    private func tempColumn(_ label: String, _ value: Double?) -> some View {
        VStack(spacing: 1) {
            Text(label)
                .font(.system(size: 8.5, weight: .medium))
                .foregroundStyle(.secondary)
            Text(value.map { Fmt.temperature($0, unit: settings.tempUnit) } ?? "—")
                .font(.system(size: 16, weight: .semibold).monospacedDigit())
                .foregroundStyle(temperatureColor(value))
                .contentTransition(.numericText())
        }
        .frame(maxWidth: .infinity)
    }

    private func fanColumn(_ fans: [Double]) -> some View {
        let maximum = fans.max()
        let idle = maximum.map { $0 < 1 } ?? false

        return VStack(spacing: 1) {
            Text("FAN")
                .font(.system(size: 8.5, weight: .medium))
                .foregroundStyle(.secondary)
            Text(fans.isEmpty ? "—" : (idle ? "Idle" : Fmt.rpm(maximum ?? 0)))
                .font(.system(size: 16, weight: .semibold).monospacedDigit())
                .foregroundStyle(idle ? Color.secondary : Color.primary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity)
        .help(
            fans.isEmpty
                ? "No fan detected"
                : (idle
                    ? "The fan is stopped while the Mac is cool. It spins up automatically under load."
                    : "Current fan speed")
        )
    }

    private func temperatureColor(_ celsius: Double?) -> Color {
        guard let celsius else { return .secondary }
        if celsius >= 95 { return Color(nsColor: .systemRed) }
        if celsius >= 80 { return Color(nsColor: .systemOrange) }
        return .primary
    }

    private func thermalStateLabel(_ state: ProcessInfo.ThermalState) -> String {
        switch state {
        case .nominal: return "Nominal"
        case .fair: return "Fair"
        case .serious: return "Serious"
        case .critical: return "Critical"
        @unknown default: return "Unknown"
        }
    }

    private func thermalStateColor(_ state: ProcessInfo.ThermalState) -> Color {
        switch state {
        case .nominal: return Color(nsColor: .systemGreen)
        case .fair: return Color(nsColor: .systemOrange)
        case .serious: return Color(nsColor: .systemOrange)
        case .critical: return Color(nsColor: .systemRed)
        @unknown default: return .secondary
        }
    }

    /* MARK: - Network */

    private func networkTile(network: NetworkMetrics, history: MetricsHistory) -> some View {
        Tile(tint: Theme.netDown) {
            VStack(spacing: 6) {
                HStack(spacing: 5) {
                    Image(systemName: "network")
                        .font(.system(size: 9.5, weight: .semibold))
                        .foregroundStyle(Theme.netDown)
                        .frame(width: 12)
                    Text("Network")
                        .font(.system(size: 10.5, weight: .medium))
                        .foregroundStyle(.secondary)
                    Spacer(minLength: 6)
                    GlassSegmentedControl(
                        options: NetworkScope.allCases.map {
                            SegmentOption(value: $0, title: $0.title)
                        },
                        selection: settings.networkScope,
                        onSelect: { settings.networkScope = $0 }
                    )
                    .help("Live rates, today's totals, or this session")
                }

                if settings.networkScope == .live {
                    liveNetwork(network: network, history: history)
                } else {
                    totalNetwork(network: network, scope: settings.networkScope)
                }
            }
        }
    }

    private func liveNetwork(network: NetworkMetrics, history: MetricsHistory) -> some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                rateRow(
                    icon: "arrow.down",
                    label: "Down",
                    value: Fmt.rate(network.downBytesPerSecond),
                    color: Theme.netDown
                )
                rateRow(
                    icon: "arrow.up",
                    label: "Up",
                    value: Fmt.rate(network.upBytesPerSecond),
                    color: Theme.netUp
                )
            }
            .frame(width: 120, alignment: .leading)

            DualSparkline(
                down: history.netDown,
                up: history.netUp,
                downColor: Theme.netDown,
                upColor: Theme.netUp
            )
            .frame(height: 34)
            .help("Download and upload over the last 60 samples")
        }
        .frame(height: 36)
    }

    private func rateRow(icon: String, label: String, value: String, color: Color) -> some View {
        HStack(spacing: 4) {
            Image(systemName: icon)
                .font(.system(size: 8, weight: .bold))
                .foregroundStyle(color)
                .frame(width: 9)
            Text(label)
                .font(.system(size: 8.5))
                .foregroundStyle(.secondary)
                .frame(width: 26, alignment: .leading)
            Text(value)
                .font(.system(size: 10.5, weight: .medium).monospacedDigit())
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
    }

    private func totalNetwork(network: NetworkMetrics, scope: NetworkScope) -> some View {
        let down = scope == .today ? network.todayDown : network.totalDown
        let up = scope == .today ? network.todayUp : network.totalUp

        return HStack(spacing: 0) {
            totalColumn(
                icon: "arrow.down",
                title: "Downloaded",
                value: Fmt.bytes(down),
                color: Theme.netDown
            )
            Divider().frame(height: 32)
            totalColumn(
                icon: "arrow.up",
                title: "Uploaded",
                value: Fmt.bytes(up),
                color: Theme.netUp
            )
        }
        .frame(height: 36)
        .help(
            scope == .today
                ? "Total traffic seen while Vitals was running today. Resets at midnight."
                : "Total traffic since Vitals launched."
        )
    }

    private func totalColumn(icon: String, title: String, value: String, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 4) {
                Image(systemName: icon)
                    .font(.system(size: 8, weight: .bold))
                    .foregroundStyle(color)
                Text(title)
                    .font(.system(size: 8.5))
                    .foregroundStyle(.secondary)
            }
            Text(value)
                .font(.system(size: 16, weight: .semibold).monospacedDigit())
                .contentTransition(.numericText())
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 8)
    }

    /* MARK: - Processes */

    private func processesTile(snapshot: MetricsSnapshot) -> some View {
        let samples = processMode == .cpu ? snapshot.topCPU : snapshot.topMemory
        let maximum = samples
            .map { processMode == .cpu ? $0.cpu : Double($0.memory) }
            .max() ?? 1

        return Tile(tint: processMode == .cpu ? Theme.cpu : Theme.memory) {
            VStack(spacing: 4) {
                HStack(spacing: 6) {
                    Image(systemName: "list.bullet")
                        .font(.system(size: 9.5, weight: .semibold))
                        .foregroundStyle(processMode == .cpu ? Theme.cpu : Theme.memory)
                        .frame(width: 12)
                    Text("Top Processes")
                        .font(.system(size: 10.5, weight: .medium))
                        .foregroundStyle(.secondary)
                    Spacer(minLength: 4)
                    GlassSegmentedControl(
                        options: [
                            SegmentOption(value: ProcessMode.cpu, title: "CPU"),
                            SegmentOption(value: ProcessMode.memory, title: "Memory")
                        ],
                        selection: processMode,
                        onSelect: onProcessModeChange
                    )
                }
                .frame(height: 23)

                ForEach(Array(samples.prefix(4))) { sample in
                    ProcessRow(
                        sample: sample,
                        fraction: maximum > 0
                            ? (processMode == .cpu ? sample.cpu : Double(sample.memory)) / maximum
                            : 0,
                        value: processMode == .cpu
                            ? Fmt.processPercent(sample.cpu)
                            : Fmt.bytes(sample.memory),
                        tint: processMode == .cpu ? Theme.cpu : Theme.memory
                    )
                }
            }
        }
    }

    /* MARK: - Footer */

    private var footer: some View {
        HStack {
            Text("Vitals 1.0 · \(Int(settings.refreshInterval))s refresh")
                .font(.system(size: 8.5))
                .foregroundStyle(.tertiary)
            Spacer()
            Button("Quit") {
                onQuit()
            }
            .buttonStyle(.plain)
            .font(.system(size: 9, weight: .medium))
            .foregroundStyle(.secondary)
            .help("Quit Vitals")
        }
        .frame(height: 16)
    }
}
