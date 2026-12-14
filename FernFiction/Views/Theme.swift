import CoreText
import SwiftUI
import UIKit

/// Trailhead Map design tokens: six flat silkscreen inks, plus the few overprint tints the valley needs.
/// Light mode is the day valley, dark mode the dusk valley. See DESIGN.md.
enum Theme {
    // MARK: Inks

    static let pine = Color(hex: 0x2F4A3A)
    static let marigold = Color(hex: 0xE7A23B)
    static let rust = Color(hex: 0xC6553A)
    static let lake = Color(hex: 0x7FA6B5)
    static let oat = Color(hex: 0xF2E6C9)
    static let charcoal = Color(hex: 0x1B1F1D)

    // MARK: Roles (adapt to day and dusk)

    /// Tint for controls: pine by day, marigold at dusk.
    static let accent = adaptive(light: 0x2F4A3A, dark: 0xE7A23B)
    /// Screen ground behind lists.
    static let ground = adaptive(light: 0xE4ECE6, dark: 0x161B18)
    /// Rows and plates on that ground.
    static let plate = adaptive(light: 0xFBF8F0, dark: 0x222D27)
    /// Body text on ground and plate.
    static let ink = adaptive(light: 0x1B1F1D, dark: 0xF2E6C9)
    /// Secondary text, tinted from the inks rather than grey.
    static let inkSoft = adaptive(light: 0x4A5A50, dark: 0xB9C2B3)
    /// Trail and "not yet reviewed" marks.
    static let trail = adaptive(light: 0xC6553A, dark: 0xE7A23B)

    static func adaptive(light: UInt32, dark: UInt32) -> Color {
        Color(UIColor { $0.userInterfaceStyle == .dark ? UIColor(hex: dark) : UIColor(hex: light) })
    }
}

extension UIColor {
    convenience init(hex: UInt32) {
        self.init(red: CGFloat((hex >> 16) & 0xFF) / 255,
                  green: CGFloat((hex >> 8) & 0xFF) / 255,
                  blue: CGFloat(hex & 0xFF) / 255,
                  alpha: 1)
    }
}

extension Color {
    init(hex: UInt32) { self.init(UIColor(hex: hex)) }
}

// MARK: Poster type

/// Big Shoulders Display (SIL Open Font License), the park-signpost voice for titles and signs only.
/// SF carries every other piece of text. Falls back to SF Compressed Black if the font can't load.
enum PosterFont {
    private static let descriptor: CTFontDescriptor? = {
        guard let url = Bundle.main.url(forResource: "big-shoulders-display-latin", withExtension: "woff2"),
              let descriptors = CTFontManagerCreateFontDescriptorsFromURL(url as CFURL) as? [CTFontDescriptor]
        else { return nil }
        return descriptors.first
    }()

    static var isAvailable: Bool { descriptor != nil }

    /// A poster face at `size` points and the given variable weight (100–900), scaled with Dynamic Type.
    static func uiFont(size: CGFloat, weight: CGFloat = 800, relativeTo style: UIFont.TextStyle = .largeTitle) -> UIFont {
        let base: UIFont
        if let descriptor {
            let wght = 0x7767_6874 // 'wght'
            let attributes = [kCTFontVariationAttribute as String: [wght: weight]] as CFDictionary
            let weighted = CTFontDescriptorCreateCopyWithAttributes(descriptor, attributes)
            base = CTFontCreateWithFontDescriptor(weighted, size, nil) as UIFont
        } else {
            base = UIFont.systemFont(ofSize: size, weight: .black, width: .compressed)
        }
        return UIFontMetrics(forTextStyle: style).scaledFont(for: base)
    }
}

/// The reading face: Libre Franklin (OFL), the American gothic that poster titles were set beside.
/// Sized from each iOS text style and scaled with Dynamic Type, so it behaves like the system font it replaces.
enum ReadingFont {
    private static let descriptor: CTFontDescriptor? = {
        guard let url = Bundle.main.url(forResource: "libre-franklin-latin", withExtension: "woff2"),
              let descriptors = CTFontManagerCreateFontDescriptorsFromURL(url as CFURL) as? [CTFontDescriptor]
        else { return nil }
        return descriptors.first
    }()

    static var isAvailable: Bool { descriptor != nil }

    static func uiFont(_ style: UIFont.TextStyle, weight: CGFloat = 400) -> UIFont {
        let size = UIFontDescriptor.preferredFontDescriptor(
            withTextStyle: style, compatibleWith: UITraitCollection(preferredContentSizeCategory: .large)).pointSize
        let base: UIFont
        if let descriptor {
            let wght = 0x7767_6874 // 'wght'
            let attributes = [kCTFontVariationAttribute as String: [wght: weight]] as CFDictionary
            base = CTFontCreateWithFontDescriptor(CTFontDescriptorCreateCopyWithAttributes(descriptor, attributes), size, nil) as UIFont
        } else {
            base = UIFont.systemFont(ofSize: size, weight: weight >= 600 ? .semibold : weight >= 500 ? .medium : .regular)
        }
        return UIFontMetrics(forTextStyle: style).scaledFont(for: base)
    }
}

extension Font {
    /// Reading text in Libre Franklin at an iOS text style's size.
    static func reading(_ style: UIFont.TextStyle, weight: CGFloat = 400) -> Font {
        Font(ReadingFont.uiFont(style, weight: weight))
    }

    static func poster(_ size: CGFloat, weight: CGFloat = 800, relativeTo style: UIFont.TextStyle = .largeTitle) -> Font {
        Font(PosterFont.uiFont(size: size, weight: weight, relativeTo: style))
    }
}

// MARK: Trail blazes

/// The painted trail marker for each genre: one ink and one shape, so no two trails look alike.
struct Blaze {
    enum Mark { case circle, square, triangle, diamond, bars }
    let mark: Mark
    let ink: Color
}

extension Genre {
    var blaze: Blaze {
        switch self {
        case .romance: Blaze(mark: .circle, ink: Theme.rust)
        case .romantasy: Blaze(mark: .diamond, ink: Theme.marigold)
        case .fantasy: Blaze(mark: .triangle, ink: Theme.pine)
        case .mystery: Blaze(mark: .square, ink: Theme.charcoal)
        case .sciFi: Blaze(mark: .circle, ink: Theme.lake)
        case .literary: Blaze(mark: .bars, ink: Theme.pine)
        case .horror: Blaze(mark: .triangle, ink: Theme.charcoal)
        case .historical: Blaze(mark: .square, ink: Theme.rust)
        }
    }

    /// The trail's name on signposts.
    var trailName: String { "\(name) Trail" }
}

/// A blaze painted on an oat plate, like a marker nailed to a trail post.
struct BlazeView: View {
    let blaze: Blaze
    var size: CGFloat = 28
    /// On its own oat plate (lists, dark grounds), or painted straight onto a signboard that is already oat.
    var plated = true

    var body: some View {
        RoundedRectangle(cornerRadius: size * 0.08)
            .fill(plated ? Theme.oat : .clear)
            .overlay(mark.padding(size * (plated ? 0.2 : 0.08)))
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }

    @ViewBuilder private var mark: some View {
        switch blaze.mark {
        case .circle: Circle().fill(blaze.ink)
        case .square: Rectangle().fill(blaze.ink)
        case .triangle: TriangleShape().fill(blaze.ink)
        case .diamond: Rectangle().fill(blaze.ink).rotationEffect(.degrees(45)).scaleEffect(0.72)
        case .bars:
            VStack(spacing: size * 0.1) {
                Rectangle().fill(blaze.ink)
                Rectangle().fill(blaze.ink)
            }
        }
    }
}

struct TriangleShape: Shape {
    func path(in r: CGRect) -> Path {
        Path { p in
            p.move(to: CGPoint(x: r.midX, y: r.minY))
            p.addLine(to: CGPoint(x: r.maxX, y: r.maxY))
            p.addLine(to: CGPoint(x: r.minX, y: r.maxY))
            p.closeSubpath()
        }
    }
}

/// Light and tints for the 3D cabins (Cabin3D.swift). Raw colours live here with the rest of the palette.
enum Scene3DPalette {
    // Skies, per genre: (day overhead, day horizon, dusk overhead, dusk horizon, dusk sun).
    static let skyRomance = (UIColor(hex: 0x6FA3C8), UIColor(hex: 0xD8E6E6), UIColor(hex: 0x2A2440),
                             UIColor(hex: 0xD9825E), UIColor(hex: 0xFF9A5C))
    static let skyRomantasy = (UIColor(hex: 0x8FA0D8), UIColor(hex: 0xEAD8E8), UIColor(hex: 0x2A1E48),
                               UIColor(hex: 0xC77AA8), UIColor(hex: 0xFF8AA8))
    static let skyFantasy = (UIColor(hex: 0x7AA6C2), UIColor(hex: 0xDDE8DA), UIColor(hex: 0x1E2A40),
                             UIColor(hex: 0xE0A060), UIColor(hex: 0xFFA860))
    static let skyMystery = (UIColor(hex: 0x7E8A86), UIColor(hex: 0x8E9A94), UIColor(hex: 0x1A201E),
                             UIColor(hex: 0x2A3330), UIColor(hex: 0x8A9A9A))
    static let skySciFi = (UIColor(hex: 0x5E90C0), UIColor(hex: 0xD0DEE8), UIColor(hex: 0x0A1020),
                           UIColor(hex: 0x3A4A78), UIColor(hex: 0x8AA8FF))
    static let skyLiterary = (UIColor(hex: 0x8AAEC4), UIColor(hex: 0xE8E2D2), UIColor(hex: 0x26283A),
                              UIColor(hex: 0xB88A6A), UIColor(hex: 0xFFB070))
    static let skyHorror = (UIColor(hex: 0x5A5654), UIColor(hex: 0x7A706C), UIColor(hex: 0x120C0C),
                            UIColor(hex: 0x3A1C1A), UIColor(hex: 0x8A3A30))
    static let skyHistorical = (UIColor(hex: 0x7EA8C8), UIColor(hex: 0xE6E0CC), UIColor(hex: 0x2A2A3E),
                                UIColor(hex: 0xCC8A58), UIColor(hex: 0xFF9A5C))
    // Sun by day and fill light.
    static let sunDay = UIColor(hex: 0xFFF1DC)
    static let sunOvercast = UIColor(hex: 0xC9D2D0)
    static let fillDay = UIColor(hex: 0xB9CCD6)
    static let fillDusk = UIColor(hex: 0x51607A)
    // Window light.
    static let warmLamp = UIColor(hex: 0xFFB45E)
    static let pinkLamp = UIColor(hex: 0xFFA6C0)
    static let cyanLamp = UIColor(hex: 0x7FD8F0)
    static let redGlow = UIColor(hex: 0xC0281E)
    static let lantern = UIColor(hex: 0xD8C27A)
    static let fairyBulb = UIColor(hex: 0xFFD9A0)
    static let firefly = UIColor(hex: 0xE8F08A)
    // Walls (multiplied over the log or stone texture).
    static let honeyWood = UIColor(hex: 0xF0C892)
    static let lavenderWood = UIColor(hex: 0xD8C8E0)
    static let naturalWood = UIColor(hex: 0xE0C8A8)
    static let weatheredWood = UIColor(hex: 0x9A9890)
    static let coolWood = UIColor(hex: 0xB8C2CC)
    static let paleStone = UIColor(hex: 0xD8D0C8)
    static let charredWood = UIColor(hex: 0x5A5250)
    static let oldStone = UIColor(hex: 0xE6D6B6)
    // Roofs.
    static let warmShingle = UIColor(hex: 0xC98E6A)
    static let plumShingle = UIColor(hex: 0x8A5A8E)
    static let slateShingle = UIColor(hex: 0x6A7A8A)
    static let mossShingle = UIColor(hex: 0x6F7F5A)
    static let metalRoof = UIColor(hex: 0x5A6670)
    static let greenShingle = UIColor(hex: 0x5E7A60)
    static let charredShingle = UIColor(hex: 0x3A3634)
    static let straw = UIColor(hex: 0xD4B060)
    // Ground (multiplied over the grass texture) and grass blades.
    static let liveGrass = UIColor(hex: 0xE2F0C8)
    static let mossGrass = UIColor(hex: 0xC8E0B0)
    static let autumnGrass = UIColor(hex: 0xEEE2B0)
    static let deadGrass = UIColor(hex: 0xB8AE8C)
    static let ashGrass = UIColor(hex: 0x7A7464)
    static let liveBlade = UIColor(hex: 0x56733A)
    static let deadBlade = UIColor(hex: 0x86805E)
    // Trees and plants.
    static let pineNeedles = UIColor(hex: 0x24402F)
    static let bush = UIColor(hex: 0x3A5A36)
    static let birchBark = UIColor(hex: 0xE8E4DA)
    static let birchLeaves = UIColor(hex: 0xB8B850)
    static let deadWood = UIColor(hex: 0x6B6660)
    static let mushroomCap = UIColor(hex: 0xC6553A)
    static let mushroomStem = UIColor(hex: 0xF2E6C9)
    static let petals = [UIColor(hex: 0xD9546B), UIColor(hex: 0xE7A23B), UIColor(hex: 0xF2E6C9), UIColor(hex: 0xB0466A)]
    // Things.
    static let glassDay = UIColor(hex: 0x2A3A44)
    static let darkInterior = UIColor(hex: 0x0C0D0C)
    static let metal = UIColor(hex: 0x9AA4AE)
    static let banner = UIColor(hex: 0xE7A23B)
    static let rug = UIColor(hex: 0x9E4A35)
    static let bookSpines = [UIColor(hex: 0x2F4A3A), UIColor(hex: 0xC6553A), UIColor(hex: 0xE7A23B), UIColor(hex: 0x7FA6B5)]
    static let smoke = UIColor(hex: 0xE8E4DC)
}
