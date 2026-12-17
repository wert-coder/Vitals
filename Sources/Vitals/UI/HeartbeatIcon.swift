import AppKit
import Combine
import SwiftUI

/// Shared visibility flag for the header animation. The controllers flip it
/// when the popover or Settings window appears, so the sweep stops completely
/// while nothing is on screen.
final class HeartbeatState: ObservableObject {
    @Published var isActive = false
}

/// The Vitals brand tile with a small bedside-monitor ECG trace. The trace
/// scrolls left at a steady rate; it is intentionally independent of CPU load.
struct HeartbeatIcon: View {
    var size: CGFloat = 28
    var active: Bool = true

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.28, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [Theme.brandTop, Theme.brandBottom],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .overlay {
                    RoundedRectangle(cornerRadius: size * 0.28, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.14), lineWidth: 0.6)
                }

            if reduceMotion {
                Image(systemName: "waveform.path.ecg")
                    .font(.system(size: size * 0.46, weight: .bold))
                    .foregroundStyle(.white)
            } else if active {
                HeartbeatSweep()
                    .padding(size * 0.16)
            } else {
                StaticHeartbeat()
                    .padding(size * 0.16)
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

/* MARK: - Live sweep */

/// Core Animation moves a pre-built trace mask, so the 30 fps sweep never
/// re-renders the SwiftUI tree around it. A SwiftUI TimelineView was the first
/// implementation, but updating the popover's display list every frame cost
/// roughly 10% CPU on an M1; the layer animation costs almost nothing.
private struct HeartbeatSweep: NSViewRepresentable {
    func makeNSView(context: Context) -> HeartbeatSweepView {
        let view = HeartbeatSweepView()
        view.start()
        return view
    }

    func updateNSView(_ nsView: HeartbeatSweepView, context: Context) {}
}

private final class HeartbeatSweepView: NSView {
    private let gradient = CAGradientLayer()
    private let trace = CAShapeLayer()
    private let visibleClip = CALayer()
    private var lastSize: CGSize = .zero
    private var isAnimating = false

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
        guard let host = layer else { return }

        host.masksToBounds = true
        visibleClip.backgroundColor = NSColor.black.cgColor
        host.mask = visibleClip

        gradient.startPoint = CGPoint(x: 0, y: 0.5)
        gradient.endPoint = CGPoint(x: 1, y: 0.5)
        gradient.locations = [0, 0.55, 1] as [NSNumber]
        gradient.colors = [
            NSColor.white.withAlphaComponent(0.34).cgColor,
            NSColor.white.withAlphaComponent(0.72).cgColor,
            NSColor.white.cgColor
        ]
        host.addSublayer(gradient)

        trace.fillColor = nil
        trace.strokeColor = NSColor.white.cgColor
        trace.lineCap = .round
        trace.lineJoin = .round
        gradient.mask = trace
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func start() {
        isAnimating = true
        applyAnimation()
    }

    override func layout() {
        super.layout()
        let size = bounds.size
        guard size.width > 0, size.height > 0, size != lastSize else { return }
        lastSize = size

        CATransaction.begin()
        CATransaction.setDisableActions(true)
        gradient.frame = CGRect(origin: .zero, size: size)
        trace.frame = CGRect(x: 0, y: 0, width: size.width * 2, height: size.height)
        trace.path = Self.makePath(size: size)
        trace.lineWidth = max(1.1, size.height * 0.075)
        /* A narrow erase gap at the leading edge; the newest samples emerge
           from it as the trace moves left. */
        visibleClip.frame = CGRect(x: 0, y: 0, width: size.width * 0.94, height: size.height)
        CATransaction.commit()

        applyAnimation()
    }

    private func applyAnimation() {
        guard isAnimating, lastSize.width > 0 else { return }
        trace.removeAnimation(forKey: "sweep")
        trace.transform = CATransform3DIdentity

        let period: CFTimeInterval = 1.4
        let now = CACurrentMediaTime()
        let phase = now.truncatingRemainder(dividingBy: period) / period

        let sweep = CABasicAnimation(keyPath: "transform.translation.x")
        sweep.fromValue = NSNumber(value: 0)
        sweep.toValue = NSNumber(value: -Double(lastSize.width))
        sweep.duration = period
        sweep.repeatCount = .infinity
        sweep.timingFunction = CAMediaTimingFunction(name: .linear)
        /* Start mid-beat and keep the phase tied to the clock, so a rebuilt
           view (or a second open) continues the sweep instead of jumping. */
        sweep.beginTime = now - phase * period
        trace.add(sweep, forKey: "sweep")
    }

    private static func makePath(size: CGSize) -> CGPath {
        let path = CGMutablePath()
        for cycle in 0..<2 {
            for (index, point) in ECG.points.enumerated() {
                let x = (CGFloat(point.x) + CGFloat(cycle)) * size.width
                /* CALayer coordinates start at the bottom-left. */
                let y = (1 - CGFloat(point.y)) * size.height
                let position = CGPoint(x: x, y: y)
                if index == 0 {
                    path.move(to: position)
                } else {
                    path.addLine(to: position)
                }
            }
        }
        return path
    }
}

/* MARK: - Deterministic frame */

/// Used for snapshots and while the header is inactive, so the same waveform
/// is drawn without a display link or a running animation.
private struct StaticHeartbeat: View {
    var body: some View {
        Canvas { context, size in
            drawTrace(in: &context, size: size, phase: 0.82)
        }
    }
}

private func drawTrace(in context: inout GraphicsContext, size: CGSize, phase: Double) {
    guard size.width > 0, size.height > 0 else { return }

    var path = Path()
    for cycle in 0..<2 {
        for (index, point) in ECG.points.enumerated() {
            let x = (Double(point.x) + Double(cycle) - phase) * size.width
            let y = Double(point.y) * size.height
            let position = CGPoint(x: x, y: y)
            if index == 0 {
                path.move(to: position)
            } else {
                path.addLine(to: position)
            }
        }
    }

    let gapWidth = max(1.0, size.width * 0.06)
    let visibleWidth = size.width - gapWidth
    var clip = Path(CGRect(origin: .zero, size: size))
    clip.addRect(CGRect(x: visibleWidth, y: 0, width: gapWidth, height: size.height))

    var traceContext = context
    traceContext.clip(to: clip, style: FillStyle(eoFill: true))
    let shading = GraphicsContext.Shading.linearGradient(
        Gradient(stops: [
            .init(color: .white.opacity(0.34), location: 0.0),
            .init(color: .white.opacity(0.72), location: 0.55),
            .init(color: .white, location: 1.0)
        ]),
        startPoint: CGPoint(x: 0, y: 0),
        endPoint: CGPoint(x: size.width, y: 0)
    )
    traceContext.stroke(
        path,
        with: shading,
        style: StrokeStyle(
            lineWidth: max(1.1, size.height * 0.075),
            lineCap: .round,
            lineJoin: .round
        )
    )
}

/// One heartbeat, normalised to a 0...1 box. Flat baseline, P bump, QRS
/// spike, T bump, then baseline again. Shared by the popover tile and the
/// menu bar readout.
enum ECG {
    static let points: [CGPoint] = [
        CGPoint(x: 0.00, y: 0.62),
        CGPoint(x: 0.08, y: 0.62),
        CGPoint(x: 0.12, y: 0.55),
        CGPoint(x: 0.16, y: 0.51),
        CGPoint(x: 0.20, y: 0.62),
        CGPoint(x: 0.28, y: 0.62),
        CGPoint(x: 0.31, y: 0.66),
        CGPoint(x: 0.34, y: 0.14),
        CGPoint(x: 0.37, y: 0.86),
        CGPoint(x: 0.40, y: 0.62),
        CGPoint(x: 0.48, y: 0.62),
        CGPoint(x: 0.54, y: 0.54),
        CGPoint(x: 0.60, y: 0.51),
        CGPoint(x: 0.66, y: 0.62),
        CGPoint(x: 0.80, y: 0.62),
        CGPoint(x: 1.00, y: 0.62)
    ]
}
