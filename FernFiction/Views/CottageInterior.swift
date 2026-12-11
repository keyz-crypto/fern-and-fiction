import SwiftUI

/// Inside the cottage, at the head of a cottage screen: a pine-panelled room with the trail's sign on the wall,
/// a window onto the valley in the current season and light, and a shelf holding one spine per book on the trail.
/// The room stays pine in both modes, like the signs; only the view through the window changes.
struct CottageInterior: View {
    let genre: Genre
    let bookCount: Int

    @Environment(\.colorScheme) private var scheme

    static let shelfHeight: CGFloat = 86
    static let inset: CGFloat = 20

    var body: some View {
        let valley = Valley.of(.current, atDusk: scheme == .dark)
        VStack(alignment: .leading, spacing: 0) {
            // The sign keeps clear of the window; at large text sizes it wraps instead of covering it.
            HStack(spacing: 0) {
            HStack(spacing: 12) {
                BlazeView(blaze: genre.blaze, size: 36, plated: false)
                Text(genre.trailName)
                    .font(.poster(30, relativeTo: .title1))
                    .foregroundStyle(Theme.charcoal)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .modifier(SignPlate())
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(genre.trailName)
            .accessibilityAddTraits(.isHeader)
                Spacer(minLength: 120 + 2 * Self.inset)
            }
            .padding(.top, 22)
            .padding(.leading, Self.inset)

            Spacer(minLength: Self.shelfHeight + 24)
        }
        .frame(maxWidth: .infinity, minHeight: 210, alignment: .topLeading)
        .background {
            Canvas { ctx, size in draw(&ctx, size, valley) }
                .accessibilityHidden(true)
        }
    }

    private func draw(_ ctx: inout GraphicsContext, _ size: CGSize, _ valley: Valley) {
        let w = size.width, h = size.height

        // Wall and its planks.
        ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .color(Theme.pine))
        var x: CGFloat = 26
        while x < w {
            ctx.fill(Path(CGRect(x: x, y: 0, width: 1.5, height: h)), with: .color(Theme.charcoal.opacity(0.22)))
            x += 26
        }

        // The window: an oat frame, the valley outside, and the cross bars.
        let win = Self.window(width: w)
        ctx.fill(Path(win.insetBy(dx: -5, dy: -5)), with: .color(Theme.oat))
        ctx.fill(Path(win), with: .color(valley.sky))
        var ridge = Path()
        ridge.move(to: CGPoint(x: win.minX, y: win.maxY))
        ridge.addLine(to: CGPoint(x: win.minX, y: win.minY + win.height * 0.56))
        ridge.addLine(to: CGPoint(x: win.minX + win.width * 0.38, y: win.minY + win.height * 0.38))
        ridge.addLine(to: CGPoint(x: win.minX + win.width * 0.7, y: win.minY + win.height * 0.58))
        ridge.addLine(to: CGPoint(x: win.maxX, y: win.minY + win.height * 0.46))
        ridge.addLine(to: CGPoint(x: win.maxX, y: win.maxY))
        ridge.closeSubpath()
        ctx.fill(ridge, with: .color(valley.ridgeFar))
        if let snow = valley.snow {
            var cap = Path()
            let peak = CGPoint(x: win.minX + win.width * 0.38, y: win.minY + win.height * 0.38)
            cap.move(to: peak)
            cap.addLine(to: CGPoint(x: peak.x + 12, y: peak.y + 7))
            cap.addLine(to: CGPoint(x: peak.x, y: peak.y + 4))
            cap.addLine(to: CGPoint(x: peak.x - 14, y: peak.y + 7))
            cap.closeSubpath()
            ctx.fill(cap, with: .color(snow))
        }
        let meadowTop = win.minY + win.height * 0.74
        ctx.fill(Path(CGRect(x: win.minX, y: meadowTop, width: win.width, height: win.maxY - meadowTop)),
                 with: .color(valley.meadow))
        var pine = Path()
        let px = win.minX + win.width * 0.24
        pine.move(to: CGPoint(x: px, y: meadowTop - 22))
        pine.addLine(to: CGPoint(x: px + 9, y: meadowTop + 2))
        pine.addLine(to: CGPoint(x: px - 9, y: meadowTop + 2))
        pine.closeSubpath()
        ctx.fill(pine, with: .color(valley.tree(0)))
        if let flower = valley.flowers.first {
            ctx.fill(Path(ellipseIn: CGRect(x: win.minX + win.width * 0.62, y: meadowTop + 6, width: 5, height: 5)),
                     with: .color(flower))
        }
        ctx.fill(Path(CGRect(x: win.midX - 2, y: win.minY, width: 4, height: win.height)), with: .color(Theme.oat))
        ctx.fill(Path(CGRect(x: win.minX, y: win.midY - 2, width: win.width, height: 4)), with: .color(Theme.oat))

        // The shelf, its spines, and the floor.
        let board = h - 30
        for (k, spine) in Self.spines(count: bookCount, width: w, shelfTop: board).enumerated() {
            let ink = Self.spineInks[k % Self.spineInks.count]
            ctx.fill(Path(spine), with: .color(ink))
            let band = k % Self.spineInks.count == Self.spineInks.count - 1 ? Theme.oat : Theme.charcoal
            ctx.fill(Path(CGRect(x: spine.minX, y: spine.minY + 8, width: spine.width, height: 3)), with: .color(band))
        }
        ctx.fill(Path(CGRect(x: 0, y: board, width: w, height: 8)), with: .color(Theme.rust))
        ctx.fill(Path(CGRect(x: 0, y: board + 8, width: w, height: h - board - 8)), with: .color(Theme.charcoal))
    }

    static let spineInks: [Color] = [Theme.oat, Theme.lake, Theme.marigold, Theme.rust, Theme.charcoal]

    /// The window, set into the wall's top right corner.
    static func window(width: CGFloat) -> CGRect {
        let w = min(120, width * 0.28)
        return CGRect(x: width - inset - w, y: 26, width: w, height: w * 0.72)
    }

    /// One spine per book standing on the shelf, left to right, as many as fit. Heights vary by position so the
    /// row reads as books, not bars; the same count and width always give the same row.
    static func spines(count: Int, width: CGFloat, shelfTop: CGFloat) -> [CGRect] {
        let heights: [CGFloat] = [56, 48, 62, 44, 58, 52, 64, 46]
        let widths: [CGFloat] = [16, 20, 14, 18, 22, 16, 18, 14]
        var out: [CGRect] = []
        var x = inset
        for k in 0..<max(0, count) {
            let sw = widths[k % widths.count], sh = heights[k % heights.count]
            guard x + sw <= width - inset else { break }
            out.append(CGRect(x: x, y: shelfTop - sh, width: sw, height: sh))
            x += sw + 3
        }
        return out
    }
}
