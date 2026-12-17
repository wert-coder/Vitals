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
    @ObservedObject var heartbeat: HeartbeatState
    let onProcessModeChange: (ProcessMode) -> Void
    let onSettings: () -> Void
    let onQuit: () -> Void

    @Environment(\.isSnapshot) private var isSnapshot

    private var contentVisible: Bool {
        isSnapshot || heartbeat.isActive
    }

    var body: some View {
        let snapshot = state.snapshot

        VStack(spacing: Theme.gap) {
            header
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
        .scaleEffect(contentVisible ? 1 : 0.97)
        .opacity(contentVisible ? 1 : 0)
        .animation(.easeOut(duration: 0.22), value: contentVisible)
        .background(AppBackdrop())
    }

    /* MARK: - Header */

    private var header: some View {
        HStack(spacing: 10) {
            HeartbeatIcon(size: 28, active: heartbeat.isActive)

            VStack(alignment: .leading, spacing: 1) {
                Text("Vitals")
                    .font(.system(size: 14, weight: .semibold))
                Text("Up \(Fmt.uptime(state.uptime))")
                    .font(.system(size: 10))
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
        .frame(height: 28)
    }

    /* MARK: - CPU */

    private func cpuTile(snapshot: MetricsSnapshot, history: MetricsHistory) -> some View {
        Tile {
            VStack(alignment: .leading, spacing: 7) {
                HStack(spacing: 6) {
                    Image(systemName: "cpu")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(Theme.cpu)
                        .frame(width: 13)
                    Text("CPU")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(.secondary)
                    Spacer(minLength: 4)
                    if settings.showGPU, let gpu = snapshot.gpu {
                        Text("GPU \(Fmt.percent(gpu.utilization))")
                            .font(.system(size: 9.5, weight: .medium).monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                    Text("\(snapshot.cpu.perCore.count) cores")
                        .font(.system(size: 9.5))
                        .foregroundStyle(.tertiary)
                }

                HStack(alignment: .center, spacing: 12) {
                    Text(Fmt.percent(snapshot.cpu.total))
                        .font(.system(size: 26, weight: .semibold).monospacedDigit())
                        .contentTransition(.numericText())
                        .frame(minWidth: 62, alignment: .leading)

                    Sparkline(
                        values: history.cpu,
                        color: Theme.cpu,
                        range: 0...1,
                        lineWidth: 1.6,
                        grid: true,
                        endpoint: true
                    )
                    .frame(height: 30)
                }
            }
        }
    }

    /* MARK: - Memory */

    private func memoryTile(memory: MemoryMetrics) -> some View {
        Tile {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 6) {
                    Image(systemName: "memorychip")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(Theme.memory)
                        .frame(width: 13)
                    Text("Memory")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(.secondary)
                    Spacer(minLength: 4)
                    PressureBadge(pressure: memory.pressure)
                        .help("Kernel memory pressure: \(memory.pressure.label)")
                }

                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text(Fmt.bytes(memory.used))
                        .font(.system(size: 18, weight: .semibold).monospacedDigit())
                        .contentTransition(.numericText())
                    Text("of \(Fmt.bytes(memory.total))")
                        .font(.system(size: 10))
                        .foregroundStyle(.secondary)
                    Spacer(minLength: 4)
                    if memory.swapUsed > 0 {
                        Text("Swap \(Fmt.bytes(memory.swapUsed))")
                            .font(.system(size: 9).monospacedDigit())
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
                .frame(height: 7)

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
        HStack(spacing: 3.5) {
            Circle()
                .fill(color)
                .frame(width: 5, height: 5)
            Text(label)
                .foregroundStyle(.secondary)
            Text(Fmt.bytesShort(value))
                .monospacedDigit()
                .foregroundStyle(.primary)
        }
        .font(.system(size: 9))
        .lineLimit(1)
    }

    /* MARK: - Temperature */

    private func temperatureTile(thermal: ThermalMetrics) -> some View {
        Tile {
            VStack(spacing: 7) {
                HStack(spacing: 6) {
                    Image(systemName: "thermometer.medium")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(Theme.temperature)
                        .frame(width: 13)
                    Text("Temperature")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(.secondary)
                    Spacer(minLength: 4)
                    Text(thermalStateLabel(thermal.thermalState))
                        .font(.system(size: 9.5, weight: .medium))
                        .foregroundStyle(thermalStateColor(thermal.thermalState))
                }

                HStack(spacing: 0) {
                    tempColumn("CPU", thermal.cpuTemp)
                    columnDivider
                    tempColumn("GPU", thermal.gpuTemp)
                    columnDivider
                    fanColumn(thermal.fanRPMs)
                }
            }
        }
    }

    private var columnDivider: some View {
        Rectangle()
            .fill(Theme.divider)
            .frame(width: 0.5, height: 30)
    }

    private func tempColumn(_ label: String, _ value: Double?) -> some View {
        VStack(spacing: 1) {
            Text(label)
                .font(.system(size: 9, weight: .medium))
                .foregroundStyle(.secondary)
            Text(value.map { Fmt.temperature($0, unit: settings.tempUnit) } ?? "—")
                .font(.system(size: 17, weight: .semibold).monospacedDigit())
                .foregroundStyle(temperatureColor(value))
                .contentTransition(.numericText())
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity)
    }

    private func fanColumn(_ fans: [Double]) -> some View {
        let maximum = fans.max()
        let idle = maximum.map { $0 < 1 } ?? false

        return VStack(spacing: 1) {
            Text("FAN")
                .font(.system(size: 9, weight: .medium))
                .foregroundStyle(.secondary)
            Text(fans.isEmpty ? "—" : (idle ? "Idle" : Fmt.rpm(maximum ?? 0)))
                .font(.system(size: 17, weight: .semibold).monospacedDigit())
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
        Tile {
            VStack(spacing: 7) {
                HStack(spacing: 6) {
                    Image(systemName: "network")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(Theme.netDown)
                        .frame(width: 13)
                    Text("Network")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(.secondary)
                    Spacer(minLength: 6)
                    SegmentedControl(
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
            .frame(width: 122, alignment: .leading)

            DualSparkline(
                down: history.netDown,
                up: history.netUp,
                downColor: Theme.netDown,
                upColor: Theme.netUp
            )
            .frame(height: 36)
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
                .font(.system(size: 9))
                .foregroundStyle(.secondary)
                .frame(width: 27, alignment: .leading)
            Text(value)
                .font(.system(size: 11, weight: .medium).monospacedDigit())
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
            Rectangle()
                .fill(Theme.divider)
                .frame(width: 0.5, height: 32)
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
                    .font(.system(size: 9))
                    .foregroundStyle(.secondary)
            }
            Text(value)
                .font(.system(size: 17, weight: .semibold).monospacedDigit())
                .contentTransition(.numericText())
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 9)
    }

    /* MARK: - Processes */

    private func processesTile(snapshot: MetricsSnapshot) -> some View {
        let samples = processMode == .cpu ? snapshot.topCPU : snapshot.topMemory
        let maximum = samples
            .map { processMode == .cpu ? $0.cpu : Double($0.memory) }
            .max() ?? 1

        return Tile {
            VStack(spacing: 3) {
                HStack(spacing: 6) {
                    Image(systemName: "list.bullet")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(processMode == .cpu ? Theme.cpu : Theme.memory)
                        .frame(width: 13)
                    Text("Top Processes")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(.secondary)
                    Spacer(minLength: 4)
                    SegmentedControl(
                        options: [
                            SegmentOption(value: ProcessMode.cpu, title: "CPU"),
                            SegmentOption(value: ProcessMode.memory, title: "Memory")
                        ],
                        selection: processMode,
                        onSelect: onProcessModeChange
                    )
                }
                .frame(height: 22)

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
        VStack(spacing: 6) {
            Rectangle()
                .fill(Theme.divider)
                .frame(height: 0.5)
            HStack {
                Text("Vitals 1.0 · \(Int(settings.refreshInterval))s refresh")
                    .font(.system(size: 9))
                    .foregroundStyle(.tertiary)
                Spacer()
                Button("Quit") {
                    onQuit()
                }
                .buttonStyle(.plain)
                .font(.system(size: 9.5, weight: .medium))
                .foregroundStyle(.secondary)
                .help("Quit Vitals")
            }
            .frame(height: 14)
        }
    }
}
