import AppKit
import SwiftUI

enum Theme {
    static let width: CGFloat = 360
    static let height: CGFloat = 600
    static let horizontalPadding: CGFloat = 14
    static let topPadding: CGFloat = 12
    static let bottomPadding: CGFloat = 10
    static let tilePadding: CGFloat = 12
    static let tileRadius: CGFloat = 14
    static let gap: CGFloat = 8

    static let cpu = Color(nsColor: .systemBlue)
    static let memory = Color(nsColor: .systemTeal)
    static let temperature = Color(nsColor: .systemOrange)
    static let netDown = Color(nsColor: .systemGreen)
    static let netUp = Color(nsColor: .systemIndigo)
    static let wired = Color(nsColor: .systemOrange)
    static let compressed = Color(nsColor: .systemIndigo)

    /* Clean, opaque surfaces: a solid card, a hairline border, and no blur or
       specular gradients. Light mode uses white cards on the window gray;
       dark mode lifts the card just above the window. */
    static let card = dynamic(light: .white, dark: NSColor(white: 1, alpha: 0.055))
    static let cardBorder = dynamic(
        light: NSColor(white: 0, alpha: 0.08),
        dark: NSColor(white: 1, alpha: 0.075)
    )
    static let track = dynamic(
        light: NSColor(white: 0, alpha: 0.08),
        dark: NSColor(white: 1, alpha: 0.08)
    )
    static let divider = dynamic(
        light: NSColor(white: 0, alpha: 0.09),
        dark: NSColor(white: 1, alpha: 0.09)
    )
    static let controlFill = dynamic(
        light: NSColor(white: 0, alpha: 0.05),
        dark: NSColor(white: 1, alpha: 0.055)
    )
    static let controlSelected = dynamic(
        light: .white,
        dark: NSColor(white: 1, alpha: 0.16)
    )

    private static func dynamic(light: NSColor, dark: NSColor) -> Color {
        Color(nsColor: NSColor(name: nil) { appearance in
            appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? dark : light
        })
    }
}
