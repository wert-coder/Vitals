import AppKit
import SwiftUI

enum Theme {
    static let width: CGFloat = 360
    static let height: CGFloat = 600
    static let horizontalPadding: CGFloat = 14
    static let topPadding: CGFloat = 12
    static let bottomPadding: CGFloat = 10
    static let tilePadding: CGFloat = 12
    static let tileRadius: CGFloat = 16
    static let gap: CGFloat = 8

    static let cpu = Color(nsColor: .systemBlue)
    static let memory = Color(nsColor: .systemTeal)
    static let temperature = Color(nsColor: .systemOrange)
    static let netDown = Color(nsColor: .systemGreen)
    static let netUp = Color(nsColor: .systemIndigo)
    static let wired = Color(nsColor: .systemOrange)
    static let compressed = Color(nsColor: .systemIndigo)

    /* The panel is a soft, lightly tinted surface. The colour is deliberately
       restrained: it gives the glass something to refract without competing
       with the data. */
    static let backdrop = dynamic(
        light: NSColor(srgbRed: 0.955, green: 0.965, blue: 0.982, alpha: 1),
        dark: NSColor(srgbRed: 0.067, green: 0.073, blue: 0.086, alpha: 1)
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
        light: NSColor(white: 1, alpha: 0.66),
        dark: NSColor(white: 1, alpha: 0.13)
    )
    static let glassFillBottom = dynamic(
        light: NSColor(white: 1, alpha: 0.38),
        dark: NSColor(white: 1, alpha: 0.055)
    )
    static let glassBorderTop = dynamic(
        light: NSColor(white: 1, alpha: 0.95),
        dark: NSColor(white: 1, alpha: 0.28)
    )
    static let glassBorderBottom = dynamic(
        light: NSColor(white: 1, alpha: 0.35),
        dark: NSColor(white: 1, alpha: 0.07)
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

            RadialGradient(
                colors: [Theme.cpu.opacity(dark ? 0.26 : 0.17), .clear],
                center: .topLeading,
                startRadius: 0,
                endRadius: 360
            )

            RadialGradient(
                colors: [Theme.memory.opacity(dark ? 0.20 : 0.13), .clear],
                center: UnitPoint(x: 0.92, y: 0.24),
                startRadius: 0,
                endRadius: 320
            )

            RadialGradient(
                colors: [Theme.temperature.opacity(dark ? 0.12 : 0.08), .clear],
                center: UnitPoint(x: 0.08, y: 0.96),
                startRadius: 0,
                endRadius: 280
            )

            LinearGradient(
                colors: [Color.white.opacity(dark ? 0.05 : 0.22), .clear],
                startPoint: .top,
                endPoint: UnitPoint(x: 0.5, y: 0.45)
            )
        }
        .ignoresSafeArea()
    }
}
