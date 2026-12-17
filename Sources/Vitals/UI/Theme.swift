import AppKit
import SwiftUI

enum Theme {
    static let width: CGFloat = 360
    static let height: CGFloat = 592
    static let horizontalPadding: CGFloat = 15
    static let topPadding: CGFloat = 12
    static let bottomPadding: CGFloat = 12
    static let tilePadding: CGFloat = 13
    static let tileRadius: CGFloat = 18
    static let gap: CGFloat = 9

    static let cpu = Color(nsColor: .systemBlue)
    static let memory = Color(nsColor: .systemTeal)
    static let temperature = Color(nsColor: .systemOrange)
    static let netDown = Color(nsColor: .systemGreen)
    static let netUp = Color(nsColor: .systemIndigo)
    static let wired = Color(nsColor: .systemOrange)
    static let compressed = Color(nsColor: .systemIndigo)
}
