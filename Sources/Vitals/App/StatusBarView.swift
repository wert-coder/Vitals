import AppKit

/// The menu bar readout: a small ECG sweep followed by the live CPU (and
/// optional temperature) text. The sweep is a Core Animation layer so the
/// menu bar keeps beating without re-rendering the status item's view tree.
final class StatusBarView: NSView {
    static let iconWidth: CGFloat = 20
    static let iconHeight: CGFloat = 17
    static let leadingPadding: CGFloat = 1
    static let iconTextGap: CGFloat = 4
    static let trailingPadding: CGFloat = 4

    private static let font = NSFont.monospacedDigitSystemFont(ofSize: 11, weight: .medium)

    /// Fixed slot width for a readout. Passing `nil` returns the icon-only
    /// width, so the menu bar never jitters as digits change.
    static func width(for text: String?) -> CGFloat {
        guard let text, !text.isEmpty else {
            return 24
        }
        let textWidth = (text as NSString).size(withAttributes: [.font: font]).width
        return ceil(
            leadingPadding
                + iconWidth
                + iconTextGap
                + textWidth
                + trailingPadding
                + 2
        )
    }

    private let iconClip = CALayer()
    private let fade = CAGradientLayer()
    private let trace = CAShapeLayer()

    private var label = ""
    private var showsLabel = true
    private var lastSize: CGSize = .zero
    private var reduceMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
        layer?.masksToBounds = true

        iconClip.masksToBounds = true
        iconClip.backgroundColor = NSColor.clear.cgColor
        layer?.addSublayer(iconClip)

        fade.startPoint = CGPoint(x: 0, y: 0.5)
        fade.endPoint = CGPoint(x: 1, y: 0.5)
        fade.locations = [0, 0.55, 1]
        iconClip.mask = fade

        trace.fillColor = nil
        trace.lineCap = .round
        trace.lineJoin = .round
        iconClip.addSublayer(trace)

        updateColors()
        NSWorkspace.shared.notificationCenter.addObserver(
            self,
            selector: #selector(accessibilityChanged),
            name: NSWorkspace.accessibilityDisplayOptionsDidChangeNotification,
            object: nil
        )
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    deinit {
        NSWorkspace.shared.notificationCenter.removeObserver(self)
    }

    override var isOpaque: Bool { false }

    func setLabel(_ text: String, showsLabel: Bool) {
        self.label = text
        self.showsLabel = showsLabel
        needsDisplay = true
    }

    override func layout() {
        super.layout()
        let size = bounds.size
        guard size.width > 0, size.height > 0, size != lastSize else { return }
        lastSize = size
        layoutIcon()
        needsDisplay = true
    }

    private func layoutIcon() {
        let width = min(Self.iconWidth, max(0, bounds.width - Self.leadingPadding * 2))
        let height = min(Self.iconHeight, max(0, bounds.height - 4))
        iconClip.frame = CGRect(
            x: Self.leadingPadding,
            y: (bounds.height - height) / 2,
            width: width,
            height: height
        )
        fade.frame = iconClip.bounds

        CATransaction.begin()
        CATransaction.setDisableActions(true)
        trace.frame = CGRect(x: 0, y: 0, width: width * 2, height: height)
        trace.path = Self.makePath(size: CGSize(width: width, height: height))
        trace.lineWidth = max(1.2, height * 0.085)
        CATransaction.commit()

        restartAnimation()
    }

    private func restartAnimation() {
        trace.removeAnimation(forKey: "sweep")
        trace.transform = CATransform3DIdentity
        guard !reduceMotion, iconClip.bounds.width > 0 else { return }

        let period: CFTimeInterval = 1.4
        let now = CACurrentMediaTime()
        let phase = now.truncatingRemainder(dividingBy: period) / period

        let sweep = CABasicAnimation(keyPath: "transform.translation.x")
        sweep.fromValue = 0
        sweep.toValue = -Double(iconClip.bounds.width)
        sweep.duration = period
        sweep.repeatCount = .infinity
        sweep.timingFunction = CAMediaTimingFunction(name: .linear)
        /* Keep the beat tied to the clock so rebuilt views continue the sweep. */
        sweep.beginTime = now - phase * period
        trace.add(sweep, forKey: "sweep")
    }

    private func updateColors() {
        effectiveAppearance.performAsCurrentDrawingAppearance {
            let color = NSColor.labelColor
            trace.strokeColor = color.cgColor
            fade.colors = [
                color.withAlphaComponent(0.38).cgColor,
                color.withAlphaComponent(0.90).cgColor,
                color.cgColor
            ]
        }
    }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        updateColors()
        needsDisplay = true
    }

    @objc private func accessibilityChanged() {
        reduceMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        restartAnimation()
    }

    override func draw(_ dirtyRect: NSRect) {
        guard showsLabel, !label.isEmpty else { return }

        let string = NSAttributedString(
            string: label,
            attributes: [
                .font: Self.font,
                .foregroundColor: NSColor.labelColor
            ]
        )
        let size = string.size()
        let x = Self.leadingPadding + Self.iconWidth + Self.iconTextGap
        let rect = NSRect(
            x: x,
            y: (bounds.height - size.height) / 2,
            width: max(0, bounds.width - x - Self.trailingPadding),
            height: size.height
        )
        string.draw(in: rect)
    }

    private static func makePath(size: CGSize) -> CGPath {
        let path = CGMutablePath()
        for cycle in 0..<2 {
            for (index, point) in ECG.points.enumerated() {
                let x = (CGFloat(point.x) + CGFloat(cycle)) * size.width
                /* Layers use bottom-left coordinates; the ECG is top-down. */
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
