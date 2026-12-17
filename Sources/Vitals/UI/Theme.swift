import AppKit
import SwiftUI

enum Theme {
    static let width: CGFloat = 348
    static let height: CGFloat = 500
    static let settingsWidth: CGFloat = 400
    static let settingsHeight: CGFloat = 300
    static let horizontalPadding: CGFloat = 12
    static let topPadding: CGFloat = 10
    static let bottomPadding: CGFloat = 8
    static let tilePadding: CGFloat = 11
    static let tileRadius: CGFloat = 20
    static let panelRadius: CGFloat = 20
    static let gap: CGFloat = 7

    /* A muted, graphite-and-steel palette. The colours stay distinguishable
       at a glance but never compete with the readings. */
    static let cpu = dynamic(
        light: NSColor(srgbRed: 0.32, green: 0.44, blue: 0.56, alpha: 1),
        dark: NSColor(srgbRed: 0.56, green: 0.69, blue: 0.79, alpha: 1)
    )
    static let memory = dynamic(
        light: NSColor(srgbRed: 0.36, green: 0.50, blue: 0.48, alpha: 1),
        dark: NSColor(srgbRed: 0.57, green: 0.70, blue: 0.68, alpha: 1)
    )
    static let netDown = dynamic(
        light: NSColor(srgbRed: 0.36, green: 0.50, blue: 0.38, alpha: 1),
        dark: NSColor(srgbRed: 0.58, green: 0.72, blue: 0.60, alpha: 1)
    )
    static let netUp = dynamic(
        light: NSColor(srgbRed: 0.41, green: 0.45, blue: 0.54, alpha: 1),
        dark: NSColor(srgbRed: 0.63, green: 0.67, blue: 0.75, alpha: 1)
    )
    static let wired = dynamic(
        light: NSColor(srgbRed: 0.55, green: 0.50, blue: 0.43, alpha: 1),
        dark: NSColor(srgbRed: 0.70, green: 0.65, blue: 0.57, alpha: 1)
    )
    static let compressed = dynamic(
        light: NSColor(srgbRed: 0.48, green: 0.46, blue: 0.52, alpha: 1),
        dark: NSColor(srgbRed: 0.66, green: 0.64, blue: 0.70, alpha: 1)
    )
    static let cached = dynamic(
        light: NSColor(white: 0.70, alpha: 1),
        dark: NSColor(white: 0.42, alpha: 1)
    )
    static let ok = dynamic(
        light: NSColor(srgbRed: 0.36, green: 0.53, blue: 0.40, alpha: 1),
        dark: NSColor(srgbRed: 0.58, green: 0.74, blue: 0.62, alpha: 1)
    )
    static let warning = dynamic(
        light: NSColor(srgbRed: 0.68, green: 0.48, blue: 0.22, alpha: 1),
        dark: NSColor(srgbRed: 0.83, green: 0.64, blue: 0.38, alpha: 1)
    )
    static let critical = dynamic(
        light: NSColor(srgbRed: 0.68, green: 0.33, blue: 0.30, alpha: 1),
        dark: NSColor(srgbRed: 0.85, green: 0.56, blue: 0.52, alpha: 1)
    )

    /* The brand tile is graphite so the ECG reads as a tool, not a gradient. */
    static let brandTop = dynamic(
        light: NSColor(white: 0.24, alpha: 1),
        dark: NSColor(white: 0.32, alpha: 1)
    )
    static let brandBottom = dynamic(
        light: NSColor(white: 0.12, alpha: 1),
        dark: NSColor(white: 0.20, alpha: 1)
    )

    /* A neutral panel with a faint cool cast; the glass does the rest. */
    static let backdrop = dynamic(
        light: NSColor(srgbRed: 0.960, green: 0.963, blue: 0.968, alpha: 1),
        dark: NSColor(srgbRed: 0.105, green: 0.108, blue: 0.114, alpha: 1)
    )

    static let track = dynamic(
        light: NSColor(white: 0, alpha: 0.08),
        dark: NSColor(white: 1, alpha: 0.10)
    )
    static let divider = dynamic(
        light: NSColor(white: 0, alpha: 0.09),
        dark: NSColor(white: 1, alpha: 0.10)
    )
    static let controlFill = dynamic(
        light: NSColor(white: 0, alpha: 0.045),
        dark: NSColor(white: 1, alpha: 0.055)
    )
    static let controlSelected = dynamic(
        light: NSColor(white: 1, alpha: 0.94),
        dark: NSColor(white: 1, alpha: 0.18)
    )

    /* Fallback surfaces for macOS 14/15 and for deterministic snapshots. The
       live app on macOS 26 uses the system Liquid Glass material instead. */
    static let glassFillTop = dynamic(
        light: NSColor(white: 1, alpha: 0.52),
        dark: NSColor(white: 1, alpha: 0.10)
    )
    static let glassFillBottom = dynamic(
        light: NSColor(white: 1, alpha: 0.24),
        dark: NSColor(white: 1, alpha: 0.04)
    )
    static let glassBorderTop = dynamic(
        light: NSColor(white: 1, alpha: 0.88),
        dark: NSColor(white: 1, alpha: 0.25)
    )
    static let glassBorderBottom = dynamic(
        light: NSColor(white: 1, alpha: 0.30),
        dark: NSColor(white: 1, alpha: 0.06)
    )

    private static func dynamic(light: NSColor, dark: NSColor) -> Color {
        Color(nsColor: NSColor(name: nil) { appearance in
            appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? dark : light
        })
    }
}

/// The tinted, softly lit surface behind the glass cards.
struct AppBackdrop: View {
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let dark = scheme == .dark
        ZStack {
            Theme.backdrop

            /* One restrained cool glow gives the glass some depth without
               turning the panel into a rainbow. */
            RadialGradient(
                colors: [Theme.cpu.opacity(dark ? 0.11 : 0.07), .clear],
                center: .topLeading,
                startRadius: 0,
                endRadius: 380
            )

            LinearGradient(
                colors: [Color.white.opacity(dark ? 0.035 : 0.16), .clear],
                startPoint: .top,
                endPoint: UnitPoint(x: 0.5, y: 0.42)
            )
        }
        .ignoresSafeArea()
    }
}
