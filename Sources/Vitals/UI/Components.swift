import AppKit
import SwiftUI

/* MARK: - Surfaces */

struct Tile<Content: View>: View {
    private let tint: Color
    private let content: Content

    init(tint: Color = .clear, @ViewBuilder content: () -> Content) {
        self.tint = tint
        self.content = content()
    }

    var body: some View {
        content
            .padding(Theme.tilePadding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background {
                RoundedRectangle(cornerRadius: Theme.tileRadius, style: .continuous)
                    .fill(.ultraThinMaterial)
                    .overlay {
                        RoundedRectangle(cornerRadius: Theme.tileRadius, style: .continuous)
                            .fill(
                                LinearGradient(
                                    colors: [
                                        Color.white.opacity(0.16),
                                        Color.white.opacity(0.0)
                                    ],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            )
                    }
                    .overlay {
                        RoundedRectangle(cornerRadius: Theme.tileRadius, style: .continuous)
                            .fill(
                                LinearGradient(
                                    colors: [
                                        tint.opacity(0.07),
                                        tint.opacity(0.015),
                                        Color.clear
                                    ],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                    }
                    .overlay {
                        RoundedRectangle(cornerRadius: Theme.tileRadius, style: .continuous)
                            .strokeBorder(
                                LinearGradient(
                                    colors: [
                                        Color.white.opacity(0.48),
                                        Color.white.opacity(0.12),
                                        Color.primary.opacity(0.05)
                                    ],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                ),
                                lineWidth: 0.8
                            )
                    }
                    .shadow(color: Color.black.opacity(0.06), radius: 6, x: 0, y: 2)
            }
    }
}

/// Soft vertical wash behind the glass cards. Kept very light so the
/// popover's own material remains the dominant surface in the live app.
struct AmbientBackdrop: View {
    var body: some View {
        ZStack {
            LinearGradient(
                colors: [
                    Theme.cpu.opacity(0.055),
                    Color.clear,
                    Theme.memory.opacity(0.035)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            LinearGradient(
                colors: [
                    Color.white.opacity(0.10),
                    Color.clear
                ],
                startPoint: .top,
                endPoint: .center
            )
        }
        .allowsHitTesting(false)
    }
}


struct Sparkline: View {
    var values: [Double]
    var color: Color
    var range: ClosedRange<Double>? = nil
    var lineWidth: CGFloat = 1.5
    var filled: Bool = true
    var grid: Bool = false
    var endpoint: Bool = false

    var body: some View {
        GeometryReader { geometry in
            let points = makePoints(in: geometry.size)
            ZStack {
                if grid {
                    ForEach(1..<4) { line in
                        Rectangle()
                            .fill(Color.primary.opacity(0.055))
                            .frame(height: 0.5)
                            .offset(y: geometry.size.height * CGFloat(line) / 4 - geometry.size.height / 2)
                    }
                }
                if filled, points.count > 1 {
                    areaPath(points, size: geometry.size)
                        .fill(
                            LinearGradient(
                                colors: [color.opacity(0.24), color.opacity(0.01)],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                }
                if points.count > 1 {
                    linePath(points)
                        .stroke(
                            color,
                            style: StrokeStyle(
                                lineWidth: lineWidth,
                                lineCap: .round,
                                lineJoin: .round
                            )
                        )
                }
                if endpoint, let last = points.last {
                    Circle()
                        .fill(color)
                        .frame(width: 4.5, height: 4.5)
                        .overlay {
                            Circle()
                                .strokeBorder(Color.white.opacity(0.75), lineWidth: 1)
                        }
                        .position(last)
                }
            }
        }
    }

    private func makePoints(in size: CGSize) -> [CGPoint] {
        guard !values.isEmpty else { return [] }

        let lower = range?.lowerBound ?? (values.min() ?? 0)
        var upper = range?.upperBound ?? (values.max() ?? 1)
        if upper <= lower {
            upper = lower + 1
        }

        let inset: CGFloat = 2
        let usableHeight = max(1, size.height - inset * 2)
        let width = max(1, size.width)
        let count = values.count

        return values.enumerated().map { index, value in
            let clamped = min(max(value, lower), upper)
            let fraction = (clamped - lower) / (upper - lower)
            let x = count == 1
                ? width / 2
                : width * CGFloat(index) / CGFloat(count - 1)
            let y = inset + usableHeight - CGFloat(fraction) * usableHeight
            return CGPoint(x: x, y: y)
        }
    }

    private func linePath(_ points: [CGPoint]) -> Path {
        var path = Path()
        guard let first = points.first else { return path }
        path.move(to: first)
        for point in points.dropFirst() {
            path.addLine(to: point)
        }
        return path
    }

    private func areaPath(_ points: [CGPoint], size: CGSize) -> Path {
        var path = linePath(points)
        guard let first = points.first, let last = points.last else { return path }
        path.addLine(to: CGPoint(x: last.x, y: size.height))
        path.addLine(to: CGPoint(x: first.x, y: size.height))
        path.closeSubpath()
        return path
    }
}

struct DualSparkline: View {
    var down: [Double]
    var up: [Double]
    var downColor: Color
    var upColor: Color
    var endpoints: Bool = true

    var body: some View {
        let maximum = max(down.max() ?? 0, up.max() ?? 0, 1)
        ZStack {
            Sparkline(
                values: down,
                color: downColor,
                range: 0...maximum,
                endpoint: endpoints
            )
            Sparkline(
                values: up,
                color: upColor,
                range: 0...maximum,
                filled: false,
                endpoint: endpoints
            )
        }
    }
}

/* MARK: - Controls */

struct SegmentOption<Value: Hashable>: Identifiable {
    let value: Value
    let title: String

    var id: Value { value }
}

struct GlassSegmentedControl<Value: Hashable>: View {
    let options: [SegmentOption<Value>]
    let selection: Value
    let onSelect: (Value) -> Void

    var body: some View {
        HStack(spacing: 2) {
            ForEach(options) { option in
                let selected = option.value == selection
                Button {
                    onSelect(option.value)
                } label: {
                    Text(option.title)
                        .font(.system(size: 9.5, weight: selected ? .semibold : .medium))
                        .foregroundStyle(selected ? Color.primary : Color.secondary)
                        .padding(.horizontal, 8)
                        .frame(height: 19)
                        .background {
                            if selected {
                                Capsule(style: .continuous)
                                    .fill(Color(nsColor: .controlBackgroundColor).opacity(0.92))
                                    .overlay {
                                        Capsule(style: .continuous)
                                            .strokeBorder(Color.white.opacity(0.40), lineWidth: 0.5)
                                    }
                                    .shadow(color: Color.black.opacity(0.12), radius: 1.5, x: 0, y: 0.5)
                            }
                        }
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(2)
        .background {
            Capsule(style: .continuous)
                .fill(Color.primary.opacity(0.055))
                .overlay {
                    Capsule(style: .continuous)
                        .strokeBorder(Color.white.opacity(0.18), lineWidth: 0.5)
                }
        }
    }
}

struct IconButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 11, weight: .semibold))
            .foregroundStyle(.secondary)
            .frame(width: 26, height: 26)
            .background {
                Circle()
                    .fill(Color.primary.opacity(configuration.isPressed ? 0.12 : 0.055))
                    .overlay {
                        Circle()
                            .strokeBorder(Color.white.opacity(0.22), lineWidth: 0.5)
                    }
            }
            .contentShape(Circle())
    }
}

/* MARK: - Data views */

struct MemoryBar: View {
    var app: Double
    var wired: Double
    var compressed: Double
    var cached: Double
    var free: Double

    var body: some View {
        GeometryReader { geometry in
            let total = max(0.0001, app + wired + compressed + cached + free)
            HStack(spacing: 0) {
                segment(app / total, color: Theme.memory, width: geometry.size.width)
                segment(wired / total, color: Theme.wired, width: geometry.size.width)
                segment(compressed / total, color: Theme.compressed, width: geometry.size.width)
                segment(cached / total, color: Color(nsColor: .systemGray).opacity(0.5), width: geometry.size.width)
                segment(free / total, color: .clear, width: geometry.size.width)
            }
            .background(Color.primary.opacity(0.06))
            .clipShape(Capsule())
        }
    }

    private func segment(_ fraction: Double, color: Color, width: CGFloat) -> some View {
        Rectangle()
            .fill(color)
            .frame(width: max(0, width * CGFloat(fraction)))
    }
}

struct PressureBadge: View {
    let pressure: MemoryPressure

    private var color: Color {
        switch pressure {
        case .normal: return Color(nsColor: .systemGreen)
        case .warning: return Color(nsColor: .systemOrange)
        case .critical: return Color(nsColor: .systemRed)
        }
    }

    var body: some View {
        HStack(spacing: 3) {
            Circle()
                .fill(color)
                .frame(width: 5, height: 5)
            Text(pressure.label)
                .font(.system(size: 9, weight: .medium))
                .foregroundStyle(color)
        }
    }
}

final class ProcessIconCache {
    static let shared = ProcessIconCache()
    private var cache: [pid_t: NSImage] = [:]

    private init() {}

    func icon(for pid: pid_t) -> NSImage? {
        if let cached = cache[pid] {
            return cached
        }
        guard let application = NSRunningApplication(processIdentifier: pid),
              let icon = application.icon else {
            return nil
        }
        if cache.count > 200 {
            cache.removeAll(keepingCapacity: true)
        }
        cache[pid] = icon
        return icon
    }
}

struct ProcessRow: View {
    let sample: ProcessSample
    let fraction: Double
    let value: String
    let tint: Color

    private var icon: NSImage? {
        ProcessIconCache.shared.icon(for: sample.pid)
    }

    private var monogram: String {
        sample.name.first.map { String($0).uppercased() } ?? "•"
    }

    var body: some View {
        HStack(spacing: 7) {
            Group {
                if let icon {
                    Image(nsImage: icon)
                        .resizable()
                        .interpolation(.high)
                        .aspectRatio(contentMode: .fit)
                } else {
                    ZStack {
                        RoundedRectangle(cornerRadius: 4.5, style: .continuous)
                            .fill(Color.primary.opacity(0.075))
                            .overlay {
                                RoundedRectangle(cornerRadius: 4.5, style: .continuous)
                                    .strokeBorder(Color.white.opacity(0.18), lineWidth: 0.5)
                            }
                        Text(monogram)
                            .font(.system(size: 8, weight: .bold, design: .rounded))
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .frame(width: 15, height: 15)

            Text(sample.name)
                .font(.system(size: 10.5, weight: .medium))
                .lineLimit(1)
                .truncationMode(.tail)

            Spacer(minLength: 4)

            ZStack(alignment: .leading) {
                Capsule(style: .continuous)
                    .fill(Color.primary.opacity(0.07))
                Capsule(style: .continuous)
                    .fill(tint.opacity(0.70))
                    .frame(width: max(3.5, 26 * CGFloat(min(1, max(0, fraction)))))
            }
            .frame(width: 26, height: 3.5)
            .help("Relative to the busiest process")

            Text(value)
                .font(.system(size: 10.5, weight: .medium).monospacedDigit())
                .foregroundStyle(.secondary)
                .frame(width: 46, alignment: .trailing)
        }
        .padding(.horizontal, 4)
        .frame(height: 20)
    }
}
