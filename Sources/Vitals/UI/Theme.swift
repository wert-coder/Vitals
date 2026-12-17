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

            RadialGradient(
                colors: [Theme.cpu.opacity(dark ? 0.30 : 0.21), .clear],
                center: .topLeading,
                startRadius: 0,
                endRadius: 360
            )

            RadialGradient(
                colors: [Theme.memory.opacity(dark ? 0.24 : 0.16), .clear],
                center: UnitPoint(x: 0.92, y: 0.24),
                startRadius: 0,
                endRadius: 320
            )

            RadialGradient(
                colors: [Theme.temperature.opacity(dark ? 0.14 : 0.09), .clear],
                center: UnitPoint(x: 0.08, y: 0.96),
                startRadius: 0,
                endRadius: 280
            )

            LinearGradient(
                colors: [Color.white.opacity(dark ? 0.06 : 0.24), .clear],
                startPoint: .top,
                endPoint: UnitPoint(x: 0.5, y: 0.45)
            )
        }
        .ignoresSafeArea()
    }
}
