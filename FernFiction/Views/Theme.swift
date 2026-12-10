import SwiftUI
import UIKit

/// Design tokens. Placeholder palette until DESIGN.md sets the visual direction (Phase 1 gate).
enum Theme {
    /// Day and night versions of each colour, picked automatically by the system appearance.
    static let fern = adaptive(light: (0x2E, 0x66, 0x48), dark: (0x8F, 0xC9, 0xA3))
    static let bark = adaptive(light: (0x5C, 0x3A, 0x28), dark: (0xD9, 0xB8, 0x9C))
    static let paper = adaptive(light: (0xF7, 0xF1, 0xE3), dark: (0x16, 0x1F, 0x1A))
    static let card = adaptive(light: (0xFF, 0xFC, 0xF5), dark: (0x22, 0x2D, 0x27))
    static let lantern = adaptive(light: (0xB8, 0x86, 0x1F), dark: (0xE8, 0xC4, 0x6E))

    static let corner: CGFloat = 14
    static let spacing: CGFloat = 16

    private static func adaptive(light: (Int, Int, Int), dark: (Int, Int, Int)) -> Color {
        Color(UIColor { traits in
            let c = traits.userInterfaceStyle == .dark ? dark : light
            return UIColor(red: CGFloat(c.0) / 255, green: CGFloat(c.1) / 255, blue: CGFloat(c.2) / 255, alpha: 1)
        })
    }
}
