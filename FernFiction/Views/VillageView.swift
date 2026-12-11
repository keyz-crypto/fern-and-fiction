import SwiftUI

/// Home tab: the village as a trail map you wander, or as a plain trail index (the VoiceOver-friendly view).
struct VillageView: View {
    let catalog: Catalog
    @Binding var path: [Route]
    @AppStorage("villageMode") private var mode: Mode = .wander
    @AppStorage("lastCottage") private var lastCottage: String = ""
    /// Screenshot hook: an anchor to scroll the map to at launch ("trail-end" or "cottage-3").
    var scrollTarget: String? = nil

    enum Mode: String, CaseIterable { case wander = "Wander", list = "List" }

    var body: some View {
        Group {
            switch mode {
            case .wander:
                TrailMapView(catalog: catalog, here: Genre(rawValue: lastCottage), scrollTarget: scrollTarget) { path.append(.cottage($0)) }
            case .list:
                TrailIndexView(catalog: catalog, here: Genre(rawValue: lastCottage))
            }
        }
        .navigationTitle("Village")
        .navigationBarTitleDisplayMode(.inline)
                .toolbar {
            ToolbarItem(placement: .principal) {
                Picker("View", selection: $mode) {
                    ForEach(Mode.allCases, id: \.self) { Text($0.rawValue) }
                }
                .pickerStyle(.segmented)
                .frame(width: 200)
            }
        }
    }
}

// MARK: - Wander: the trail map

/// Ink assignments for the valley by day (light mode) and at dusk (dark mode).
struct Valley {
    let sky, sun, ridgeFar, ridgeMid, meadow, contour, tree, trail, wall, roof, window, door, title: Color
    let sunY: CGFloat

    static let day = Valley(
        sky: Color(hex: 0x7FA6B5), sun: Theme.marigold, ridgeFar: Color(hex: 0x5E8798), ridgeMid: Theme.pine,
        meadow: Color(hex: 0xDCE4CF), contour: Color(hex: 0xC2CFB6), tree: Theme.pine, trail: Theme.rust,
        wall: Theme.oat, roof: Theme.rust, window: Theme.pine, door: Theme.charcoal, title: Theme.charcoal,
        sunY: 300)

    static let dusk = Valley(
        sky: Color(hex: 0x26364A), sun: Theme.marigold, ridgeFar: Color(hex: 0x3B5566), ridgeMid: Theme.pine,
        meadow: Color(hex: 0x18211C), contour: Color(hex: 0x26332C), tree: Color(hex: 0x2F4A3A), trail: Theme.marigold,
        wall: Color(hex: 0x3A4A42), roof: Color(hex: 0x8A3F2C), window: Theme.marigold, door: Theme.charcoal, title: Theme.oat,
        sunY: 262)
}

/// Where everything sits on the map, worked out from the screen width.
struct TrailLayout {
    let width: CGFloat
    static let meadowTop: CGFloat = 400
    static let firstStop: CGFloat = 500
    static let spacing: CGFloat = 196

    var height: CGFloat { TrailLayout.firstStop + CGFloat(Genre.allCases.count - 1) * TrailLayout.spacing + 230 }

    func isLeft(_ i: Int) -> Bool { i % 2 == 0 }

    /// Centre of cottage i's house.
    func house(_ i: Int) -> CGPoint {
        CGPoint(x: width * (isLeft(i) ? 0.27 : 0.73), y: TrailLayout.firstStop + CGFloat(i) * TrailLayout.spacing)
    }

    /// Where the trail meets cottage i: its side facing the middle of the valley.
    func door(_ i: Int) -> CGPoint {
        let h = house(i)
        return CGPoint(x: h.x + (isLeft(i) ? 40 : -40), y: h.y + 4)
    }

    var trailhead: CGPoint { CGPoint(x: width * 0.5, y: TrailLayout.meadowTop + 6) }
    var trailEnd: CGPoint { CGPoint(x: width * 0.5, y: height - 70) }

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
                let hold = CGPoint(x: j.x, y: j.y + 126)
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
    private static let trailStroke = StrokeStyle(lineWidth: 4, lineCap: .round, dash: [10, 9])

    var body: some View {
        let valley = scheme == .dark ? Valley.dusk : Valley.day
        GeometryReader { geo in
            let layout = TrailLayout(width: geo.size.width)
            ScrollViewReader { proxy in
                ScrollView {
                    ZStack(alignment: .topLeading) {
                        ValleyBackdrop(layout: layout, valley: valley)

                        Group {
                            layout.trail.trim(from: 0, to: drawn).stroke(style: Self.trailStroke)
                            layout.spurs.trim(from: 0, to: drawn).stroke(style: Self.trailStroke)
                        }
                        .foregroundStyle(valley.trail)
                        .accessibilityHidden(true)

                        PosterHeader(valley: valley)
                            .padding(.horizontal, 20)
                            .padding(.top, 28)

                        ForEach(Array(Genre.allCases.enumerated()), id: \.element) { i, genre in
                            CottageMarker(genre: genre, count: catalog.books(in: genre).count, valley: valley,
                                          isHere: genre == here, leftSide: layout.isLeft(i)) { open(genre) }
                                .id("cottage-\(i)")
                                .position(markerCentre(layout, i))
                        }

                        TrailEndSign(valley: valley, isSample: catalog.isSample)
                            .id("trail-end")
                            .position(x: layout.trailEnd.x, y: layout.trailEnd.y + 26)
                    }
                    .frame(width: geo.size.width, height: layout.height)
                }
                .scrollIndicators(.hidden)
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

    /// The marker is house above signpost, 168 wide; place it so the house sits on its map point,
    /// with the signpost hanging toward the outer edge, away from the trail.
    private func markerCentre(_ layout: TrailLayout, _ i: Int) -> CGPoint {
        let h = layout.house(i)
        let x = h.x + (layout.isLeft(i) ? 14 : -14)
        let half = CottageMarker.width / 2 + 12
        return CGPoint(x: min(max(x, half), layout.width - half), y: h.y + 34)
    }
}

/// Sky, sun, ridges, meadow, contour lines and pine stands: flat silkscreen layers, drawn once.
struct ValleyBackdrop: View {
    let layout: TrailLayout
    let valley: Valley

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

            ctx.fill(Path(CGRect(x: 0, y: 0, width: w, height: 460)), with: .color(valley.sky))
            ctx.fill(Path(ellipseIn: CGRect(x: w * 0.82 - 46, y: valley.sunY - 46, width: 92, height: 92)), with: .color(valley.sun))
            ctx.fill(ridge([(0, 314), (0.14, 276), (0.3, 304), (0.47, 258), (0.63, 292), (0.8, 266), (1, 306)], bottom: 460),
                     with: .color(valley.ridgeFar))
            ctx.fill(ridge([(0, 352), (0.18, 320), (0.36, 348), (0.55, 322), (0.74, 356), (0.9, 330), (1, 346)], bottom: 460),
                     with: .color(valley.ridgeMid))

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
            func pine(_ x: CGFloat, _ base: CGFloat, _ h: CGFloat) {
                for tier in 0..<2 {
                    let top = base - h + CGFloat(tier) * h * 0.32
                    let half = h * (0.26 + CGFloat(tier) * 0.08)
                    var t = Path()
                    t.move(to: CGPoint(x: x, y: top))
                    t.addLine(to: CGPoint(x: x + half, y: top + h * 0.5))
                    t.addLine(to: CGPoint(x: x - half, y: top + h * 0.5))
                    t.closeSubpath()
                    ctx.fill(t, with: .color(valley.tree))
                }
                ctx.fill(Path(CGRect(x: x - 2.5, y: base - h * 0.18, width: 5, height: h * 0.18)), with: .color(valley.tree))
            }
            for i in Genre.allCases.indices {
                let h = layout.house(i)
                let side: CGFloat = layout.isLeft(i) ? 0.86 : 0.14
                let baseY = h.y + 120
                pine(w * side, baseY, 46)
                pine(w * side + (layout.isLeft(i) ? -26 : 26), baseY + 18, 36)
                pine(w * side + (layout.isLeft(i) ? 18 : -18), baseY + 30, 30)
            }
        }
        .frame(width: layout.width, height: layout.height)
        .accessibilityHidden(true)
    }
}

/// The poster header set into the sky.
struct PosterHeader: View {
    let valley: Valley

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Fern & Fiction")
                .font(.poster(60))
                .foregroundStyle(valley.title)
                .accessibilityAddTraits(.isHeader)
            Text("Nine trails, one for every kind of reader. Pick a cottage to see its books.")
                .font(.subheadline.weight(.medium))
                .foregroundStyle(valley.title.opacity(0.85))
                .frame(maxWidth: 250, alignment: .leading)
        }
        .padding(.top, 96)
    }
}

/// One genre cottage: a house with its signpost underneath. The whole marker is one button.
struct CottageMarker: View {
    static let width: CGFloat = 168

    let genre: Genre
    let count: Int
    let valley: Valley
    let isHere: Bool
    let leftSide: Bool
    let open: () -> Void

    var body: some View {
        Button(action: open) {
            VStack(alignment: leftSide ? .leading : .trailing, spacing: 6) {
                ZStack(alignment: .top) {
                    House(valley: valley)
                        .frame(width: 72, height: 62)
                    if isHere {
                        HerePin().offset(y: -36)
                    }
                }
                .padding(leftSide ? .leading : .trailing, 34)

                VStack(spacing: 0) {
                HStack(spacing: 8) {
                    BlazeView(blaze: genre.blaze, size: 26, plated: false)
                    VStack(alignment: .leading, spacing: 0) {
                        Text(genre.name)
                            .font(.poster(22, relativeTo: .headline))
                            .foregroundStyle(Theme.charcoal)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                        Text(count == 1 ? "1 book" : "\(count) books")
                            .font(.caption.weight(.medium))
                            .foregroundStyle(Theme.charcoal.opacity(0.75))
                    }
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 7)
                .frame(minHeight: 44)
                .background(Theme.oat, in: RoundedRectangle(cornerRadius: 2))
                    Rectangle().fill(valley.title).frame(width: 4, height: 12)
                }
            }
            .frame(width: CottageMarker.width, alignment: leftSide ? .leading : .trailing)
            .contentShape(Rectangle())
        }
        .buttonStyle(MarkerPress())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(genre.name) cottage, \(count == 1 ? "1 book" : "\(count) books")\(isHere ? ", you are here" : "")")
        .accessibilityAddTraits(.isButton)
    }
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
                Rectangle().fill(valley.door)
                    .frame(width: w * 0.18, height: h * 0.32)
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
            .font(.footnote.weight(.medium))
            .multilineTextAlignment(.center)
            .foregroundStyle(Theme.charcoal)
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(Theme.oat, in: RoundedRectangle(cornerRadius: 2))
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
                                Text(genre.trailName).font(.headline).foregroundStyle(Theme.ink)
                                let n = catalog.books(in: genre).count
                                Text(n == 1 ? "1 book" : "\(n) books")
                                    .font(.subheadline).foregroundStyle(Theme.inkSoft)
                            }
                            Spacer()
                            if genre == here {
                                Text("You are here")
                                    .font(.caption.weight(.semibold))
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
