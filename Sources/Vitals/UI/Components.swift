import AppKit
import SwiftUI

/* MARK: - Surfaces */

private struct SnapshotKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    /// Snapshots and offscreen renders use a hand-drawn glass approximation
    /// because the system glass material is not captured by `cacheDisplay`.
    var isSnapshot: Bool {
        get { self[SnapshotKey.self] }
        set { self[SnapshotKey.self] = newValue }
    }
}

extension View {
    func glassSurface(
        cornerRadius: CGFloat,
        tint: Color? = nil,
        interactive: Bool = false,
        transparent: Bool = false
    ) -> some View {
        modifier(
            GlassSurface(
                cornerRadius: cornerRadius,
                tint: tint,
                interactive: interactive,
                transparent: transparent
            )
        )
    }
}

/// Native Liquid Glass on macOS 26, with a matching translucent fallback for
/// older releases and for offscreen snapshots.
struct GlassSurface: ViewModifier {
    var cornerRadius: CGFloat
    var tint: Color?
    var interactive: Bool
    var transparent: Bool

    @Environment(\.isSnapshot) private var isSnapshot
    @Environment(\.colorScheme) private var scheme

    func body(content: Content) -> some View {
        if #available(macOS 26.0, *), !isSnapshot {
            let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
            if transparent, !interactive {
                /* Clear glass keeps the cards airy and lets the backdrop glow
                   show through; small controls stay regular for contrast. */
                content.glassEffect(
                    .clear.tint(tint?.opacity(0.10)),
                    in: shape
                )
            } else {
                content.glassEffect(
                    .regular
                        .tint(tint?.opacity(0.16))
                        .interactive(interactive),
                    in: shape
                )
            }
        } else {
            let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
            let dark = scheme == .dark

            content
                .background {
                    ZStack {
                        shape.fill(
                            LinearGradient(
                                colors: [Theme.glassFillTop, Theme.glassFillBottom],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        if let tint {
                            shape.fill(tint.opacity(dark ? 0.12 : 0.08))
                        }
                        shape.fill(
                            LinearGradient(
                                colors: [Color.white.opacity(dark ? 0.16 : 0.46), .clear],
                                startPoint: .top,
                                endPoint: UnitPoint(x: 0.5, y: 0.42)
                            )
                        )
                        shape.fill(
                            LinearGradient(
                                colors: [.clear, Color.black.opacity(dark ? 0.16 : 0.04)],
                                startPoint: UnitPoint(x: 0.5, y: 0.62),
                                endPoint: .bottom
                            )
                        )
                    }
                    .clipShape(shape)
                    .shadow(
                        color: Color.black.opacity(dark ? 0.34 : 0.09),
                        radius: 9,
                        x: 0,
                        y: 4
                    )
                }
                .overlay {
                    shape.strokeBorder(
                        LinearGradient(
                            colors: [Theme.glassBorderTop, Theme.glassBorderBottom],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 0.8
                    )
                }
        }
    }
}

struct Tile<Content: View>: View {
    private let content: Content
    private let tint: Color?

    init(tint: Color? = nil, @ViewBuilder content: () -> Content) {
        self.tint = tint
        self.content = content()
    }

    var body: some View {
        content
            .padding(.horizontal, Theme.tilePadding)
            .padding(.vertical, 9)
            .frame(maxWidth: .infinity, alignment: .leading)
            .glassSurface(cornerRadius: Theme.tileRadius, tint: tint, transparent: true)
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
                            .fill(Color.primary.opacity(0.05))
                            .frame(height: 0.5)
                            .offset(y: geometry.size.height * CGFloat(line) / 4 - geometry.size.height / 2)
                    }
                }
                if filled, points.count > 1 {
                    areaPath(points, size: geometry.size)
                        .fill(
                            LinearGradient(
                                colors: [color.opacity(0.20), color.opacity(0.01)],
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
                        .frame(width: 4, height: 4)
                        .overlay {
                            Circle()
                                .strokeBorder(Color.white.opacity(0.65), lineWidth: 0.8)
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

struct SegmentedControl<Value: Hashable>: View {
    let options: [SegmentOption<Value>]
    let selection: Value
    let onSelect: (Value) -> Void

    @Namespace private var selectionNamespace

    var body: some View {
        HStack(spacing: 1) {
            ForEach(options) { option in
                let selected = option.value == selection
                Button {
                    onSelect(option.value)
                } label: {
                    Text(option.title)
                        .font(.system(size: 9.5, weight: selected ? .semibold : .medium))
                        .foregroundStyle(selected ? Color.primary : Color.secondary)
                        .padding(.horizontal, 7)
                        .frame(height: 20)
                        .background {
                            if selected {
                                Capsule(style: .continuous)
                                    .fill(Theme.controlSelected)
                                    .overlay {
                                        Capsule(style: .continuous)
                                            .strokeBorder(
                                                LinearGradient(
                                                    colors: [
                                                        Theme.glassBorderTop,
                                                        Theme.glassBorderBottom
                                                    ],
                                                    startPoint: .top,
                                                    endPoint: .bottom
                                                ),
                                                lineWidth: 0.6
                                            )
                                    }
                                    .shadow(color: Color.black.opacity(0.12), radius: 2, x: 0, y: 1)
                                    .matchedGeometryEffect(
                                        id: "selection",
                                        in: selectionNamespace
                                    )
                            }
                        }
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(2)
        .glassSurface(cornerRadius: 999)
        .animation(
            .spring(response: 0.28, dampingFraction: 0.86),
            value: selection
        )
    }
}

struct GlassPicker<Value: Hashable>: View {
    let options: [SegmentOption<Value>]
    let selection: Value
    let onSelect: (Value) -> Void
    var width: CGFloat = 184

    private var selectedTitle: String {
        options.first { $0.value == selection }?.title ?? ""
    }

    var body: some View {
        Menu {
            ForEach(options) { option in
                Button(option.title) {
                    onSelect(option.value)
                }
            }
        } label: {
            HStack(spacing: 6) {
                Text(selectedTitle)
                    .font(.system(size: 11, weight: .medium))
                    .lineLimit(1)
                Spacer(minLength: 4)
            }
            .padding(.horizontal, 9)
            .frame(width: width, height: 24, alignment: .leading)
        }
        .menuStyle(.borderlessButton)
        .frame(width: width, height: 24)
        .glassSurface(cornerRadius: 10, interactive: true)
        .contentShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
    }
}

struct IconButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 10.5, weight: .semibold))
            .foregroundStyle(.secondary)
            .frame(width: 24, height: 24)
            .glassSurface(cornerRadius: 12, interactive: true)
            .scaleEffect(configuration.isPressed ? 0.94 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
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
                segment(cached / total, color: Color(nsColor: .systemGray).opacity(0.55), width: geometry.size.width)
                segment(free / total, color: .clear, width: geometry.size.width)
            }
            .background(Theme.track)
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
        HStack(spacing: 4) {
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
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .fill(Color.primary.opacity(0.075))
                            .overlay {
                                RoundedRectangle(cornerRadius: 6, style: .continuous)
                                    .strokeBorder(Theme.divider, lineWidth: 0.5)
                            }
                        Text(monogram)
                            .font(.system(size: 8, weight: .bold, design: .rounded))
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .frame(width: 16, height: 16)

            Text(sample.name)
                .font(.system(size: 11, weight: .medium))
                .lineLimit(1)
                .truncationMode(.tail)

            Spacer(minLength: 4)

            ZStack(alignment: .leading) {
                Capsule(style: .continuous)
                    .fill(Theme.track)
                Capsule(style: .continuous)
                    .fill(tint.opacity(0.65))
                    .frame(width: max(3.5, 28 * CGFloat(min(1, max(0, fraction)))))
            }
            .frame(width: 28, height: 4)
            .help("Relative to the busiest process")

            Text(value)
                .font(.system(size: 10.5, weight: .medium).monospacedDigit())
                .foregroundStyle(.secondary)
                .frame(width: 48, alignment: .trailing)
        }
        .frame(height: 21)
    }
}
