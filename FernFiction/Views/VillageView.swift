import SwiftUI

/// Home tab: the village in 3D (Wander), as the flat trail map (Map), or as a plain trail index (List).
struct VillageView: View {
    let catalog: Catalog
    @Binding var path: [Route]
    @AppStorage("villageMode") private var mode: Mode = .wander
    @AppStorage("lastCottage") private var lastCottage: String = ""
    @Environment(\.dynamicTypeSize) private var typeSize
    /// Screenshot hook: an anchor to scroll the map to at launch ("trail-end" or "cottage-3").
    var scrollTarget: String? = nil
    /// Opens the quiz from the "Help me choose" sign at the top of the village, in every view.
    var openQuiz: () -> Void = {}

    enum Mode: String, CaseIterable { case wander = "Wander", map = "Map", list = "List" }

    var body: some View {
        Group {
            switch mode {
            case .wander:
                Village3DView(catalog: catalog, here: Genre(rawValue: lastCottage)) { path.append(.cottage($0)) }
            case .map:
                TrailMapView(catalog: catalog, here: Genre(rawValue: lastCottage), scrollTarget: scrollTarget) { path.append(.cottage($0)) }
            case .list:
                TrailIndexView(catalog: catalog, here: Genre(rawValue: lastCottage))
            }
        }
        // A sign with its words on it: an icon alone in the bar read as one more village signpost.
        .safeAreaInset(edge: .top, spacing: 0) {
            HStack {
                Button(action: openQuiz) {
                    HStack(spacing: 8) {
                        // At accessibility sizes the words alone fill the sign, so it stays one line.
                        if !typeSize.isAccessibilitySize {
                            Image(systemName: "signpost.right").font(.reading(.body, weight: 700))
                        }
                        VStack(alignment: .leading, spacing: 0) {
                            Text("Help me choose").font(.poster(22, relativeTo: .headline))
                                .lineLimit(1)
                                .minimumScaleFactor(0.8)
                            // At accessibility sizes the sign keeps only its name, so it doesn't cover the
                            // village; VoiceOver reads the same line as its hint.
                            if !typeSize.isAccessibilitySize {
                                Text("A few questions, then books with why").font(.reading(.caption1, weight: 500))
                            }
                        }
                    }
                    .foregroundStyle(Theme.charcoal)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 6)
                    .frame(minHeight: 44)
                    .modifier(SignPlate())
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .dynamicTypeSize(...DynamicTypeSize.accessibility1)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Help me choose")
                .accessibilityHint("A few questions, then a handful of books with why each was picked")
                .accessibilityAddTraits(.isButton)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
        }
        .navigationTitle("Village")
        .navigationBarTitleDisplayMode(.inline)
                .toolbar {
            // Segment labels don't grow with Dynamic Type, so at accessibility sizes the switch becomes a menu, whose
            // label and choices do.
            ToolbarItem(placement: .principal) {
                if typeSize.isAccessibilitySize {
                    Picker("View", selection: $mode) {
                        ForEach(Mode.allCases, id: \.self) { Text($0.rawValue) }
                    }
                    .pickerStyle(.menu)
                    .tint(Theme.accent)
                } else {
                    Picker("View", selection: $mode) {
                        ForEach(Mode.allCases, id: \.self) { Text($0.rawValue) }
                    }
                    .pickerStyle(.segmented)
                    .frame(width: 260)
                }
            }
        }
    }
}

// MARK: - Wander: the trail map

/// The valley's season. It follows the calendar, flipped for southern-hemisphere regions; the `season`
/// default (`-season winter` at launch) overrides it for screenshots.
enum Season: String, CaseIterable {
    case spring, summer, autumn, winter

    /// Regions that lie mostly south of the equator, where December is summer.
    static let southernRegions: Set<String> = ["AR", "AU", "BO", "BR", "BW", "CL", "FJ", "LS", "MG", "MZ", "NA",
                                                "NZ", "PE", "PY", "SZ", "UY", "ZA", "ZM", "ZW"]

    static func at(_ date: Date, calendar: Calendar = .current, southern: Bool = false) -> Season {
        let month = calendar.component(.month, from: date)
        let north: Season = switch month {
        case 3...5: .spring
        case 6...8: .summer
        case 9...11: .autumn
        default: .winter
        }
        guard southern else { return north }
        return switch north { case .spring: .autumn; case .summer: .winter; case .autumn: .spring; case .winter: .summer }
    }

    static var current: Season {
        if let pinned = UserDefaults.standard.string(forKey: "season").flatMap(Season.init) { return pinned }
        return at(Date(), southern: southernRegions.contains(Locale.current.region?.identifier ?? ""))
    }
}

/// Ink assignments for the valley by day (light mode) and at dusk (dark mode), in each season.
struct Valley {
    var sky, sun, ridgeFar, ridgeMid, meadow, contour, tree, trail, wall, roof, window, door, title: Color
    var sunY: CGFloat
    /// Spring: flower dots in the meadow, in these inks by turn.
    var flowers: [Color] = []
    /// Autumn: pines take these inks by turn.
    var treeTints: [Color] = []
    /// Winter: snow caps on the ridge peaks.
    var snow: Color? = nil

    func tree(_ k: Int) -> Color { treeTints.isEmpty ? tree : treeTints[k % treeTints.count] }

    static func of(_ season: Season, atDusk: Bool) -> Valley {
        var v = atDusk ? Valley.dusk : Valley.day
        switch season {
        case .summer: break
        case .spring: v.flowers = atDusk ? [Theme.marigold] : [Theme.rust, Theme.marigold]
        case .autumn: v.treeTints = atDusk ? [v.roof, v.tree, Theme.marigold, v.tree] : [Theme.rust, Theme.pine, Theme.marigold]
        case .winter:
            v.snow = Theme.oat
            // Lake screened over the meadow: snow light by day, moonlit blue-black at dusk.
            v.meadow = atDusk ? Color(hex: 0x172024) : Color(hex: 0xE6EDEF)
            v.contour = atDusk ? Color(hex: 0x26323A) : Color(hex: 0xCAD8DD)
        }
        return v
    }

    /// Every palette the app can show, for the contrast tests.
    static var all: [(name: String, valley: Valley)] {
        Season.allCases.flatMap { s in [("\(s) day", of(s, atDusk: false)), ("\(s) dusk", of(s, atDusk: true))] }
    }

    static let day = Valley(
        sky: Color(hex: 0x7FA6B5), sun: Theme.marigold, ridgeFar: Color(hex: 0x5E8798), ridgeMid: Theme.pine,
        meadow: Color(hex: 0xDCE4CF), contour: Color(hex: 0xC2CFB6), tree: Theme.pine, trail: Theme.rust,
        wall: Theme.oat, roof: Theme.rust, window: Theme.pine, door: Theme.charcoal, title: Theme.charcoal,
        sunY: 300)

    static let dusk = Valley(
        sky: Color(hex: 0x26364A), sun: Theme.marigold, ridgeFar: Color(hex: 0x3B5566), ridgeMid: Theme.pine,
        meadow: Color(hex: 0x18211C), contour: Color(hex: 0x26332C), tree: Color(hex: 0x2F4A3A), trail: Theme.marigold,
        wall: Color(hex: 0x3A4A42), roof: Color(hex: 0xB04D35), window: Theme.marigold, door: Theme.charcoal, title: Theme.oat,
        sunY: 262)
}

/// Where everything sits on the map, worked out from the screen width.
struct TrailLayout {
    let width: CGFloat
    /// The tallest signboard, measured at the reader's text size. Larger text makes taller boards, so the
    /// trail waits longer beside each cottage and the cottages move apart to keep every board clear.
    var boardHeight: CGFloat = TrailLayout.standardBoardHeight

    static let meadowTop: CGFloat = 400
    static let firstStop: CGFloat = 500
    static let standardBoardHeight: CGFloat = 56
    static let standardSpacing: CGFloat = 196
    static let standardHold: CGFloat = 126

    /// Distance between cottages: enough for a board and its post to end above the next house and its pin.
    var spacing: CGFloat { max(TrailLayout.standardSpacing, boardHeight + 120) }
    /// How far the trail runs straight down past a junction before it crosses: until it is below the board.
    /// spacing − hold stays at least 56 pt for every board height, which keeps the trail running downhill.
    var hold: CGFloat { max(TrailLayout.standardHold, boardHeight + 64) }

    var height: CGFloat { trailEnd.y + 70 }

    func isLeft(_ i: Int) -> Bool { i % 2 == 0 }

    /// Centre of cottage i's house.
    func house(_ i: Int) -> CGPoint {
        CGPoint(x: width * (isLeft(i) ? 0.27 : 0.73), y: TrailLayout.firstStop + CGFloat(i) * spacing)
    }

    /// Where the trail meets cottage i: its side facing the middle of the valley.
    func door(_ i: Int) -> CGPoint {
        let h = house(i)
        return CGPoint(x: h.x + (isLeft(i) ? 40 : -40), y: h.y + 4)
    }

    var trailhead: CGPoint { CGPoint(x: width * 0.5, y: TrailLayout.meadowTop + 6) }
    /// The trail ends 56 pt below its last straight run, the same margin it keeps between cottages,
    /// so the last stretch also runs downhill however long the runs get.
    var trailEnd: CGPoint { CGPoint(x: width * 0.5, y: junction(Genre.allCases.count - 1).y + hold + 56) }

    /// Where the main trail passes cottage i: on the far side of the valley's middle from the cottage,
    /// so it never runs under the signpost hanging below the house.
    func junction(_ i: Int) -> CGPoint {
        CGPoint(x: width * 0.5 + (isLeft(i) ? 32 : -32), y: door(i).y - 26)
    }

    /// The main trail: down from the trailhead, past each junction, to the trail's end.
    /// It holds its line beside each cottage and crosses the valley between cottages.
    var trail: Path {
        Path { p in
            let first = junction(0)
            p.move(to: trailhead)
            p.addCurve(to: first, control1: CGPoint(x: trailhead.x, y: (trailhead.y + first.y) / 2),
                       control2: CGPoint(x: first.x, y: (trailhead.y + first.y) / 2))
            for i in Genre.allCases.indices {
                let j = junction(i)
                let hold = CGPoint(x: j.x, y: j.y + self.hold)
                // Leave the junction straight down, drift a few points, and arrive straight down again,
                // so every joint is tangent-continuous (no hook where the curves meet).
                let m = CGPoint(x: j.x + (isLeft(i) ? 7 : -7), y: (j.y + hold.y) / 2)
                p.addCurve(to: m, control1: CGPoint(x: j.x, y: j.y + 30), control2: CGPoint(x: m.x, y: m.y - 30))
                p.addCurve(to: hold, control1: CGPoint(x: m.x, y: m.y + 30), control2: CGPoint(x: hold.x, y: hold.y - 30))
                let next = i + 1 < Genre.allCases.count ? junction(i + 1) : trailEnd
                p.addCurve(to: next, control1: CGPoint(x: hold.x, y: hold.y + 50),
                           control2: CGPoint(x: next.x, y: next.y - 50))
            }
        }
    }

    // MARK: Cottage markers
    // A marker is a house with its signboard hanging below. It is anchored by its top-left corner, so when
    // larger text makes the signboard taller the board grows downward and the house stays on its map point
    // (centring it, as before, moved the house up and away from the end of its side path).

    static let markerWidth: CGFloat = 168
    static let houseSize = CGSize(width: 72, height: 62)
    /// The gap between the marker's outer edge and its house.
    static let houseInset: CGFloat = 34
    static let houseToBoard: CGFloat = 6
    static let postHeight: CGFloat = 12
    /// How far the "you are here" pin rises above the house.
    static let pinRise: CGFloat = 36
    static let edgeMargin: CGFloat = 12

    /// Top-left corner of cottage i's marker. The clamp keeps it on screen; it never engages at 304 pt and wider.
    func markerOrigin(_ i: Int) -> CGPoint {
        let h = house(i)
        let fromHouse = TrailLayout.houseInset + TrailLayout.houseSize.width / 2
        let left = isLeft(i) ? h.x - fromHouse : h.x + fromHouse - TrailLayout.markerWidth
        let x = min(max(left, TrailLayout.edgeMargin), width - TrailLayout.edgeMargin - TrailLayout.markerWidth)
        return CGPoint(x: x, y: h.y - 34)
    }

    /// Where cottage i's house is drawn.
    func houseRect(_ i: Int) -> CGRect {
        let o = markerOrigin(i)
        let x = isLeft(i) ? o.x + TrailLayout.houseInset
                          : o.x + TrailLayout.markerWidth - TrailLayout.houseInset - TrailLayout.houseSize.width
        return CGRect(origin: CGPoint(x: x, y: o.y), size: TrailLayout.houseSize)
    }

    /// Where cottage i's signboard is drawn, given the board's measured size (it depends on the text size).
    /// The board hangs on the marker's outer edge.
    func boardRect(_ i: Int, size: CGSize) -> CGRect {
        let o = markerOrigin(i)
        let w = min(size.width, TrailLayout.markerWidth)
        let x = isLeft(i) ? o.x : o.x + TrailLayout.markerWidth - w
        return CGRect(x: x, y: o.y + TrailLayout.houseSize.height + TrailLayout.houseToBoard, width: w, height: size.height)
    }

    /// Short side paths from the main trail to each cottage door.
    var spurs: Path {
        Path { p in
            for i in Genre.allCases.indices {
                let j = junction(i), d = door(i)
                // Branches off just below the junction, already heading toward the door, so it reads as a Y
                // rather than a second stroke laid over the trail.
                let toward: CGFloat = d.x < j.x ? -1 : 1
                p.move(to: CGPoint(x: j.x, y: j.y + 8))
                p.addQuadCurve(to: d, control: CGPoint(x: j.x + toward * 18, y: d.y))
            }
        }
    }
}

struct TrailMapView: View {
    let catalog: Catalog
    let here: Genre?
    var scrollTarget: String? = nil
    let open: (Genre) -> Void

    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var drawn: CGFloat = 0
    @State private var boardHeight = TrailLayout.standardBoardHeight
    /// The poster header's measured height, so the valley art can start below it at any text size.
    @State private var headerHeight: CGFloat = 0
    private static let trailStroke = StrokeStyle(lineWidth: 4, lineCap: .round, dash: [10, 9])

    var body: some View {
        let valley = Valley.of(.current, atDusk: scheme == .dark)
        GeometryReader { geo in
            let layout = TrailLayout(width: geo.size.width, boardHeight: boardHeight)
            // The header starts below the navigation bar and the "Help me choose" sign (both in the safe area).
            // When it reaches past the top of the valley art, a band of plain sky is added above the art, so
            // the title and intro never sit on the sun, the ridges or under the sign.
            let headerTop = geo.safeAreaInsets.top + 12
            let extraSky = max(0, headerTop + headerHeight + 20 - ValleyBackdrop.artTop)
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(spacing: 0) {
                    valley.sky.frame(height: extraSky)
                    ZStack(alignment: .topLeading) {
                        ValleyBackdrop(layout: layout, valley: valley)

                        Group {
                            layout.trail.trim(from: 0, to: drawn).stroke(style: Self.trailStroke)
                            layout.spurs.trim(from: 0, to: drawn).stroke(style: Self.trailStroke)
                        }
                        .foregroundStyle(valley.trail)
                        .accessibilityHidden(true)

                        ForEach(Array(Genre.allCases.enumerated()), id: \.element) { i, genre in
                            CottageMarker(genre: genre, count: catalog.books(in: genre).count, valley: valley,
                                          isHere: genre == here, leftSide: layout.isLeft(i)) { open(genre) }
                                // Alignment guides place the marker without growing its frame, so scrolling to
                                // "cottage-i" centres the marker itself (padding made the frame start at the top).
                                .alignmentGuide(.leading) { _ in -layout.markerOrigin(i).x }
                                .alignmentGuide(.top) { _ in -layout.markerOrigin(i).y }
                                .id("cottage-\(i)")
                        }

                        TrailEndSign(valley: valley, isSample: catalog.isSample)
                            .id("trail-end")
                            .position(x: layout.trailEnd.x, y: layout.trailEnd.y + 26)
                    }
                    .frame(width: geo.size.width, height: layout.height)
                    }
                    .overlay(alignment: .topLeading) {
                        PosterHeader(valley: valley)
                            .background(GeometryReader { Color.clear.preference(key: HeaderHeightKey.self, value: $0.size.height) })
                            .padding(.horizontal, 20)
                            .padding(.top, headerTop)
                    }
                }
                .scrollIndicators(.hidden)
                .onPreferenceChange(BoardHeightKey.self) { if $0 > 0 { boardHeight = $0 } }
                .onPreferenceChange(HeaderHeightKey.self) { if $0 > 0 { headerHeight = $0 } }
                .background(valley.meadow)
                .ignoresSafeArea(edges: .top)
                .onAppear {
                    guard drawn == 0 else { return }
                    if reduceMotion { drawn = 1 } else {
                        withAnimation(.timingCurve(0.16, 1, 0.3, 1, duration: 1.8)) { drawn = 1 }
                    }
                    // One frame later, once the scroll view knows its height; otherwise .center lands as .top.
                    if let scrollTarget {
                        DispatchQueue.main.async {
                            proxy.scrollTo(scrollTarget, anchor: scrollTarget == "trail-end" ? .bottom : .center)
                        }
                    }
                }
            }
        }
    }
}

/// Sky, sun, ridges, meadow, contour lines and pine stands: flat silkscreen layers, drawn once.
struct ValleyBackdrop: View {
    let layout: TrailLayout
    let valley: Valley

    static let skyHeight: CGFloat = 460
    /// The highest point of the art: the top of the dusk sun (sunY 262 − radius 46), a few points above the ridges.
    static let artTop: CGFloat = 212
    static let sunX: CGFloat = 0.82
    static let sunRadius: CGFloat = 46
    /// Ridge outlines as (fraction of width, y) points.
    static let farRidge: [(CGFloat, CGFloat)] = [(0, 314), (0.14, 276), (0.3, 304), (0.47, 258), (0.63, 292), (0.8, 266), (1, 306)]
    static let midRidge: [(CGFloat, CGFloat)] = [(0, 352), (0.18, 320), (0.36, 348), (0.55, 322), (0.74, 356), (0.9, 330), (1, 346)]

    var body: some View {
        Canvas { ctx, size in
            let w = size.width
            func ridge(_ pts: [(CGFloat, CGFloat)], bottom: CGFloat) -> Path {
                Path { p in
                    p.move(to: CGPoint(x: 0, y: bottom))
                    for (fx, y) in pts { p.addLine(to: CGPoint(x: fx * w, y: y)) }
                    p.addLine(to: CGPoint(x: w, y: bottom))
                    p.closeSubpath()
                }
            }

            let r = Self.sunRadius
            ctx.fill(Path(CGRect(x: 0, y: 0, width: w, height: Self.skyHeight)), with: .color(valley.sky))
            ctx.fill(Path(ellipseIn: CGRect(x: w * Self.sunX - r, y: valley.sunY - r, width: 2 * r, height: 2 * r)), with: .color(valley.sun))
            // Winter: a cap on each peak, its lower edge cut in a zigzag like a printed snowline.
            func snowCaps(_ pts: [(CGFloat, CGFloat)]) {
                guard let snow = valley.snow else { return }
                for k in 1..<(pts.count - 1) where pts[k].1 < pts[k - 1].1 && pts[k].1 < pts[k + 1].1 {
                    let peak = CGPoint(x: pts[k].0 * w, y: pts[k].1)
                    func toward(_ q: (CGFloat, CGFloat)) -> CGPoint {
                        CGPoint(x: peak.x + (q.0 * w - peak.x) * 0.34, y: peak.y + (q.1 - peak.y) * 0.34)
                    }
                    let l = toward(pts[k - 1]), r = toward(pts[k + 1])
                    var cap = Path()
                    cap.move(to: peak)
                    cap.addLine(to: r)
                    cap.addLine(to: CGPoint(x: (peak.x + r.x) / 2, y: r.y - 4))
                    cap.addLine(to: CGPoint(x: peak.x, y: max(l.y, r.y) + 1))
                    cap.addLine(to: CGPoint(x: (peak.x + l.x) / 2, y: l.y - 4))
                    cap.addLine(to: l)
                    cap.closeSubpath()
                    ctx.fill(cap, with: .color(snow))
                }
            }
            ctx.fill(ridge(Self.farRidge, bottom: Self.skyHeight), with: .color(valley.ridgeFar))
            snowCaps(Self.farRidge)
            ctx.fill(ridge(Self.midRidge, bottom: Self.skyHeight), with: .color(valley.ridgeMid))
            snowCaps(Self.midRidge)

            // The meadow's top edge is the near hill line.
            var meadow = Path()
            meadow.move(to: CGPoint(x: 0, y: size.height))
            for (fx, y) in [(0.0, 396.0), (0.22, 384.0), (0.5, 400.0), (0.76, 382.0), (1.0, 394.0)] {
                meadow.addLine(to: CGPoint(x: fx * w, y: y))
            }
            meadow.addLine(to: CGPoint(x: w, y: size.height))
            meadow.closeSubpath()
            ctx.fill(meadow, with: .color(valley.meadow))

            // Contour lines: the map under the trail.
            var y: CGFloat = 470
            var k = 0
            while y < size.height - 40 {
                var line = Path()
                line.move(to: CGPoint(x: 0, y: y))
                var x: CGFloat = 0
                while x <= w {
                    line.addLine(to: CGPoint(x: x, y: y + 9 * sin((x / w) * .pi * 2.4 + CGFloat(k) * 1.3)))
                    x += 6
                }
                ctx.stroke(line, with: .color(valley.contour), lineWidth: 1.5)
                y += 98
                k += 1
            }

            // Pine stands on the side of the valley each cottage isn't on.
            var treeCount = 0
            func pine(_ x: CGFloat, _ base: CGFloat, _ h: CGFloat) {
                let ink = valley.tree(treeCount)
                treeCount += 1
                for tier in 0..<2 {
                    let top = base - h + CGFloat(tier) * h * 0.32
                    let half = h * (0.26 + CGFloat(tier) * 0.08)
                    var t = Path()
                    t.move(to: CGPoint(x: x, y: top))
                    t.addLine(to: CGPoint(x: x + half, y: top + h * 0.5))
                    t.addLine(to: CGPoint(x: x - half, y: top + h * 0.5))
                    t.closeSubpath()
                    ctx.fill(t, with: .color(ink))
                }
                ctx.fill(Path(CGRect(x: x - 2.5, y: base - h * 0.18, width: 5, height: h * 0.18)), with: .color(ink))
            }
            // Spring: a scatter of flowers below each pine stand, away from the cottages.
            let petals: [(CGFloat, CGFloat)] = [(-30, 44), (-12, 52), (6, 46), (22, 56), (-20, 62), (34, 48), (0, 64)]
            for i in Genre.allCases.indices {
                let h = layout.house(i)
                let side: CGFloat = layout.isLeft(i) ? 0.86 : 0.14
                let baseY = h.y + 120
                pine(w * side, baseY, 46)
                pine(w * side + (layout.isLeft(i) ? -26 : 26), baseY + 18, 36)
                pine(w * side + (layout.isLeft(i) ? 18 : -18), baseY + 30, 30)
                for (k, (dx, dy)) in petals.enumerated() where !valley.flowers.isEmpty {
                    let c = CGPoint(x: w * side + dx, y: baseY + dy)
                    ctx.fill(Path(ellipseIn: CGRect(x: c.x - 3, y: c.y - 3, width: 6, height: 6)),
                             with: .color(valley.flowers[(i + k) % valley.flowers.count]))
                }
            }
        }
        .frame(width: layout.width, height: layout.height)
        .accessibilityHidden(true)
    }
}

/// The poster header set into the sky.
struct PosterHeader: View {
    let valley: Valley
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Fern & Fiction")
                .font(.poster(60))
                .foregroundStyle(valley.title)
                .accessibilityAddTraits(.isHeader)
            Text("Eight trails, one for every kind of reader. Pick a cottage to see its books.")
                .font(.reading(.subheadline, weight: 500))
                .foregroundStyle(valley.title.opacity(0.85))
                .frame(maxWidth: typeSize.isAccessibilitySize ? .infinity : 250, alignment: .leading)
        }
    }
}

/// The poster header's height on the map.
struct HeaderHeightKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = max(value, nextValue()) }
}

/// One genre cottage: a house with its signpost underneath. The whole marker is one button.
struct CottageMarker: View {
    let genre: Genre
    let count: Int
    let valley: Valley
    let isHere: Bool
    let leftSide: Bool
    let open: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var doorOpen = false

    /// The door swings open onto a lit room, then the cottage screen slides in. Under Reduce Motion the
    /// screen opens at once.
    private func enter() {
        guard !doorOpen else { return }
        guard !reduceMotion else { open(); return }
        withAnimation(.easeOut(duration: 0.24)) { doorOpen = true }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.28) { open() }
        // Shut it again once the cottage screen has covered the map, so it is closed when the reader comes back.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.9) {
            var quiet = Transaction()
            quiet.disablesAnimations = true
            withTransaction(quiet) { doorOpen = false }
        }
    }

    var body: some View {
        Button(action: enter) {
            VStack(alignment: leftSide ? .leading : .trailing, spacing: 6) {
                ZStack(alignment: .top) {
                    House(valley: valley, doorOpen: doorOpen)
                        .frame(width: TrailLayout.houseSize.width, height: TrailLayout.houseSize.height)
                    if isHere {
                        HerePin().offset(y: -TrailLayout.pinRise)
                    }
                }
                .padding(leftSide ? .leading : .trailing, TrailLayout.houseInset)

                VStack(spacing: 0) {
                    Signboard(genre: genre, count: count)
                    Rectangle().fill(valley.title).frame(width: 4, height: TrailLayout.postHeight)
                }
            }
            .frame(width: TrailLayout.markerWidth, alignment: leftSide ? .leading : .trailing)
            .contentShape(Rectangle())
        }
        .buttonStyle(MarkerPress())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(genre.name) cottage, \(count == 1 ? "1 book" : "\(count) books")\(isHere ? ", you are here" : "")")
        .accessibilityAddTraits(.isButton)
    }
}

/// The oat board on a cottage's post: the trail's blaze, its name in the poster face, and its book count.
struct Signboard: View {
    let genre: Genre
    let count: Int
    @Environment(\.dynamicTypeSize) private var typeSize

    /// Signs stay oat with charcoal lettering in both modes. The routed line is charcoal too.
    static let fill = Theme.oat
    static let routing = Theme.charcoal

    /// A name split into words, with "&" kept on the end of the word before it ("Mystery &", "Thriller").
    static func nameLines(_ name: String) -> [String] {
        var lines: [String] = []
        for word in name.split(separator: " ").map(String.init) {
            if word == "&", let last = lines.popLast() { lines.append(last + " &") } else { lines.append(word) }
        }
        return lines
    }

    private var bookCount: some View {
        Text(count == 1 ? "1 book" : "\(count) books")
            .font(.reading(.caption1, weight: 500))
            .foregroundStyle(Theme.charcoal.opacity(0.75))
    }

    var body: some View {
        Group {
            if typeSize.isAccessibilitySize {
                // The board is too narrow for large lettering beside the blaze, and wrapping broke names
                // mid-word ("Roman-ce"). The blaze goes on top and each word gets its own line, shrinking
                // to fit if it must, so a word is never split.
                VStack(alignment: .leading, spacing: 4) {
                    BlazeView(blaze: genre.blaze, size: 26, plated: false)
                    VStack(alignment: .leading, spacing: 0) {
                        ForEach(Self.nameLines(genre.name), id: \.self) { line in
                            Text(line)
                                .font(.poster(22, relativeTo: .headline))
                                .lineLimit(1)
                                .minimumScaleFactor(0.5)
                        }
                    }
                    .foregroundStyle(Theme.charcoal)
                    .accessibilityElement(children: .combine)
                    bookCount
                }
            } else {
                HStack(spacing: 8) {
                    BlazeView(blaze: genre.blaze, size: 26, plated: false)
                    VStack(alignment: .leading, spacing: 0) {
                        Text(genre.name)
                            .font(.poster(22, relativeTo: .headline))
                            .foregroundStyle(Theme.charcoal)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                        bookCount
                    }
                }
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .frame(minHeight: 44)
        .modifier(SignPlate())
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .background(GeometryReader { Color.clear.preference(key: BoardHeightKey.self, value: $0.size.height) })
    }
}

/// The oat board every sign is printed on, with a charcoal line routed just inside its edge as on a carved
/// trail sign. By day oat and the pale meadow are 1.06:1, so the routed line is what outlines the board.
struct SignPlate: ViewModifier {
    func body(content: Content) -> some View {
        content
            .background(Signboard.fill, in: RoundedRectangle(cornerRadius: 2))
            .overlay(RoundedRectangle(cornerRadius: 1).strokeBorder(Signboard.routing, lineWidth: 1.25).padding(3)
                .accessibilityHidden(true))
    }
}

/// The tallest signboard on the map, so the trail layout can make room for it.
struct BoardHeightKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = max(value, nextValue()) }
}

/// Signposts dip slightly when pressed.
struct MarkerPress: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .animation(.easeOut(duration: 0.15), value: configuration.isPressed)
    }
}

struct House: View {
    let valley: Valley
    var doorOpen = false

    var body: some View {
        GeometryReader { g in
            let w = g.size.width, h = g.size.height
            ZStack(alignment: .topLeading) {
                TriangleShape().fill(valley.roof)
                    .frame(width: w, height: h * 0.46)
                Rectangle().fill(valley.wall)
                    .frame(width: w * 0.78, height: h * 0.56)
                    .offset(x: w * 0.11, y: h * 0.44)
                Rectangle().fill(valley.window)
                    .frame(width: w * 0.18, height: h * 0.18)
                    .offset(x: w * 0.2, y: h * 0.56)
                // The lit room behind the door, then the door, which folds toward its hinge as it opens.
                Rectangle().fill(Theme.marigold)
                    .frame(width: w * 0.18, height: h * 0.32)
                    .offset(x: w * 0.56, y: h * 0.68)
                Rectangle().fill(valley.door)
                    .frame(width: w * 0.18, height: h * 0.32)
                    .scaleEffect(x: doorOpen ? 0.18 : 1, anchor: .leading)
                    .offset(x: w * 0.56, y: h * 0.68)
            }
        }
        .accessibilityHidden(true)
    }
}

/// The marigold "you are here" pin over the last cottage visited.
struct HerePin: View {
    var body: some View {
        VStack(spacing: 0) {
            Circle().fill(Theme.marigold)
                .overlay(Circle().fill(Theme.charcoal).padding(6))
                .frame(width: 22, height: 22)
            TriangleShape().fill(Theme.marigold)
                .rotationEffect(.degrees(180))
                .frame(width: 12, height: 9)
                .offset(y: -2)
        }
        .accessibilityHidden(true)
    }
}

struct TrailEndSign: View {
    let valley: Valley
    var isSample = false

    var body: some View {
        Text(isSample ? "End of the trail. These are sample books while the catalog is built."
                      : "End of the trail. More cottages as the catalog grows.")
            .font(.reading(.footnote, weight: 500))
            .multilineTextAlignment(.center)
            .foregroundStyle(Theme.charcoal)
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .modifier(SignPlate())
            .frame(maxWidth: 260)
    }
}

// MARK: - List: the trail index

struct TrailIndexView: View {
    let catalog: Catalog
    let here: Genre?

    var body: some View {
        List {
            Section {
                Text("Fern & Fiction")
                    .font(.poster(44))
                    .foregroundStyle(Theme.ink)
                    .accessibilityAddTraits(.isHeader)
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)
                    .listRowInsets(EdgeInsets(top: 4, leading: 4, bottom: 0, trailing: 4))
            }
            if catalog.isSample {
                Section { SampleBanner() }
            }
            Section("Trails") {
                ForEach(Genre.allCases) { genre in
                    NavigationLink(value: Route.cottage(genre)) {
                        HStack(spacing: 14) {
                            BlazeView(blaze: genre.blaze, size: 30)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(genre.trailName).font(.reading(.body, weight: 600)).foregroundStyle(Theme.ink)
                                let n = catalog.books(in: genre).count
                                Text(n == 1 ? "1 book" : "\(n) books")
                                    .font(.reading(.subheadline)).foregroundStyle(Theme.inkSoft)
                            }
                            Spacer()
                            if genre == here {
                                Text("You are here")
                                    .font(.reading(.caption1, weight: 600))
                                    .foregroundStyle(Theme.charcoal)
                                    .padding(.horizontal, 8).padding(.vertical, 3)
                                    .background(Theme.marigold, in: Capsule())
                            }
                        }
                        .padding(.vertical, 4)
                    }
                    .listRowBackground(Theme.plate)
                }
            }
        }
        .scrollContentBackground(.hidden)
        .background(Theme.ground)
    }
}
