import SceneKit
import SpriteKit
import SwiftUI
import UIKit

// MARK: - Themes

/// How a genre's cabin looks. Every cottage starts from the same cabin and is dressed for its genre: Romance is
/// warm and cared for, Mystery & Thriller abandoned in fog, Horror worse, Sci-Fi an observatory, and so on.
struct CabinTheme {
    enum Walls { case logs, stone }
    enum Windows { case lit, boarded, boardedGlowing }
    enum Trees { case pine, birch, dead }
    enum Extra: Hashable {
        case flowerBoxes, smoke, lantern, deadTree, fairyLights, fireflies, mushrooms, tower, observatory, dish,
             fence, bench, roofHole, bushes, pathLanterns
    }

    struct Sky {
        var dayTop, dayHorizon, duskTop, duskHorizon, duskSun: UIColor
        init(_ c: (UIColor, UIColor, UIColor, UIColor, UIColor)) {
            (dayTop, dayHorizon, duskTop, duskHorizon, duskSun) = c
        }
    }

    var name: String
    var seed: UInt64
    /// The genre painted on the trail sign in the foreground (set by `of`).
    var sign: Genre? = nil
    var walls: Walls = .logs
    var wallTint: UIColor
    var roofTint: UIColor
    var roofThickness: Float = 0.14
    /// Extra pitch on one roof side, radians: a sagging roof.
    var roofSag: Float = 0
    /// Random lean on logs and boards, radians: 0 is square and kept.
    var wear: Float = 0
    var porch = true
    var windows: Windows = .lit
    var windowGlow: UIColor = Scene3DPalette.warmLamp
    var doorAjar = false
    var extras: Set<Extra> = []
    var trees: Trees = .pine
    var grassTint: UIColor = Scene3DPalette.liveGrass
    var blade: UIColor = Scene3DPalette.liveBlade
    var sky: Sky
    /// Overcast by day (a flat grey sun) instead of sunshine.
    var overcast = false
    var stars = false
    var fogDay: (start: CGFloat, end: CGFloat) = (24, 70)
    var fogDusk: (start: CGFloat, end: CGFloat) = (16, 55)
    var saturation: CGFloat = 1.05

    static let romance = CabinTheme(
        name: "Romance", seed: 7, wallTint: Scene3DPalette.honeyWood, roofTint: Scene3DPalette.warmShingle,
        extras: [.flowerBoxes, .smoke, .bushes, .pathLanterns], sky: Sky(Scene3DPalette.skyRomance), saturation: 1.08)

    static let romantasy = CabinTheme(
        name: "Romantasy", seed: 11, wallTint: Scene3DPalette.lavenderWood, roofTint: Scene3DPalette.plumShingle,
        windowGlow: Scene3DPalette.pinkLamp, extras: [.fairyLights, .fireflies, .mushrooms, .flowerBoxes, .bushes, .pathLanterns],
        grassTint: Scene3DPalette.mossGrass, sky: Sky(Scene3DPalette.skyRomantasy), stars: true, saturation: 1.1)

    static let fantasy = CabinTheme(
        name: "Fantasy", seed: 17, wallTint: Scene3DPalette.naturalWood, roofTint: Scene3DPalette.slateShingle,
        extras: [.tower, .smoke, .lantern, .mushrooms, .pathLanterns], grassTint: Scene3DPalette.mossGrass,
        sky: Sky(Scene3DPalette.skyFantasy), stars: true)

    static let mystery = CabinTheme(
        name: "Mystery & Thriller", seed: 13, wallTint: Scene3DPalette.weatheredWood,
        roofTint: Scene3DPalette.mossShingle, roofSag: 0.07, wear: 0.05, windows: .boarded, doorAjar: true,
        extras: [.lantern, .deadTree], grassTint: Scene3DPalette.deadGrass, blade: Scene3DPalette.deadBlade,
        sky: Sky(Scene3DPalette.skyMystery), overcast: true, fogDay: (6, 30), fogDusk: (4, 22), saturation: 0.62)

    static let sciFi = CabinTheme(
        name: "Science Fiction", seed: 19, wallTint: Scene3DPalette.coolWood, roofTint: Scene3DPalette.metalRoof,
        windowGlow: Scene3DPalette.cyanLamp, extras: [.observatory, .dish, .pathLanterns], sky: Sky(Scene3DPalette.skySciFi),
        stars: true, fogDay: (30, 90), fogDusk: (24, 80))

    static let literary = CabinTheme(
        name: "Literary", seed: 23, walls: .stone, wallTint: Scene3DPalette.paleStone,
        roofTint: Scene3DPalette.greenShingle, extras: [.bench, .smoke, .bushes, .pathLanterns], trees: .birch,
        grassTint: Scene3DPalette.autumnGrass, sky: Sky(Scene3DPalette.skyLiterary), saturation: 0.95)

    static let horror = CabinTheme(
        name: "Horror", seed: 29, wallTint: Scene3DPalette.charredWood, roofTint: Scene3DPalette.charredShingle,
        roofSag: 0.12, wear: 0.09, windows: .boardedGlowing, windowGlow: Scene3DPalette.redGlow, doorAjar: true,
        extras: [.roofHole, .deadTree], trees: .dead, grassTint: Scene3DPalette.ashGrass,
        blade: Scene3DPalette.deadBlade, sky: Sky(Scene3DPalette.skyHorror), overcast: true,
        fogDay: (10, 38), fogDusk: (5, 26), saturation: 0.6)

    static let historical = CabinTheme(
        name: "Historical", seed: 31, walls: .stone, wallTint: Scene3DPalette.oldStone,
        roofTint: Scene3DPalette.straw, roofThickness: 0.38, porch: false, extras: [.fence, .smoke, .bushes, .pathLanterns],
        sky: Sky(Scene3DPalette.skyHistorical))

    static func of(_ genre: Genre) -> CabinTheme {
        var theme = base(genre)
        theme.sign = genre
        return theme
    }

    private static func base(_ genre: Genre) -> CabinTheme {
        switch genre {
        case .romance: .romance
        case .romantasy: .romantasy
        case .fantasy: .fantasy
        case .mystery: .mystery
        case .sciFi: .sciFi
        case .literary: .literary
        case .horror: .horror
        case .historical: .historical
        }
    }
}

// MARK: - Scene

/// Builds one cabin on its patch of meadow, lit for day or dusk. Sizes are in metres; the door faces +z.
@MainActor
enum CabinScene {
    static let cameraName = "camera"
    static let cameraAt = SCNVector3(4.6, 3.0, 11.2)
    static let lookAt = SCNVector3(0, 1.9, 0)
    static let fieldOfView: CGFloat = 64
    static func bloom(dusk: Bool) -> CGFloat { dusk ? 0.7 : 0.12 }

    // Cabin footprint.
    static let width: Float = 6.0, depth: Float = 4.4
    static let logRadius: Float = 0.16, logRows = 8
    static var rowStep: Float { logRadius * 2 * 0.9 }
    static let footing: Float = 0.45
    static var wallTop: Float { footing + Float(logRows) * rowStep }
    static let pitch: Float = 0.66 // about 38 degrees
    static let stoneThickness: Float = 0.4
    static let doorX: Float = -0.9
    /// The doorway cut through the front wall: its half width and the height of its top above the footing.
    static let doorHalf: Float = 0.55, doorTop: Float = 2.05

    static func make(theme: CabinTheme, dusk: Bool) -> SCNScene {
        var rng = Lcg(seed: theme.seed)
        let scene = SCNScene()
        let root = scene.rootNode

        environment(scene, theme: theme, dusk: dusk, &rng)
        root.addChildNode(ground(theme))
        root.addChildNode(cabin(theme: theme, dusk: dusk, &rng))
        trees(root, theme: theme, &rng)
        path(root, &rng)
        plants(root, theme: theme, &rng)
        extras(root, theme: theme, dusk: dusk, &rng)
        signpost(root, theme: theme, dusk: dusk)
        lights(root, theme: theme, dusk: dusk)
        root.addChildNode(camera(theme: theme, dusk: dusk))
        return scene
    }

    // MARK: Materials

    private static var images: [String: UIImage] = [:]
    private static var tinted: [String: UIImage] = [:]

    static func image(_ name: String) -> UIImage? {
        if let hit = images[name] { return hit }
        let bundle = Bundle(for: TextureBundleMarker.self)
        guard let path = bundle.path(forResource: name, ofType: "jpg"),
              let image = UIImage(contentsOfFile: path) else { return nil }
        images[name] = image
        return image
    }

    /// The colour map multiplied by `tint` (white leaves it as photographed).
    static func colorMap(_ set: String, tint: UIColor) -> UIImage? {
        let key = "\(set)-\(tint.description)"
        if let hit = tinted[key] { return hit }
        guard let base = image("\(set)-color") else { return nil }
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let out = UIGraphicsImageRenderer(size: base.size, format: format).image { ctx in
            base.draw(at: .zero)
            tint.setFill()
            ctx.fill(CGRect(origin: .zero, size: base.size), blendMode: .multiply)
        }
        tinted[key] = out
        return out
    }

    /// A physically based material from one of the texture sets, tiled `repeats` times and tinted.
    static func textured(_ set: String, repeats: (Float, Float), tint: UIColor = .white,
                         roughness: CGFloat = 0.85, rotate: Bool = false) -> SCNMaterial {
        let m = SCNMaterial()
        m.lightingModel = .physicallyBased
        if let map = colorMap(set, tint: tint) { m.diffuse.contents = map } else { m.diffuse.contents = tint }
        m.normal.contents = image("\(set)-normal")
        if let rough = image("\(set)-roughness") { m.roughness.contents = rough } else { m.roughness.contents = roughness }
        m.metalness.contents = 0.0
        var t = SCNMatrix4MakeScale(repeats.0, repeats.1, 1)
        if rotate { t = SCNMatrix4Mult(SCNMatrix4MakeRotation(.pi / 2, 0, 0, 1), t) }
        for p in [m.diffuse, m.normal, m.roughness] {
            p.contentsTransform = t
            p.wrapS = .repeat
            p.wrapT = .repeat
            p.mipFilter = .linear
        }
        return m
    }

    static func plain(_ color: UIColor, roughness: CGFloat = 0.9, metalness: CGFloat = 0, emission: UIColor? = nil,
                      emissionIntensity: CGFloat = 1) -> SCNMaterial {
        let m = SCNMaterial()
        m.lightingModel = .physicallyBased
        m.diffuse.contents = color
        m.roughness.contents = roughness
        m.metalness.contents = metalness
        if let emission {
            m.emission.contents = emission
            m.emission.intensity = emissionIntensity
        }
        return m
    }

    static func node(_ geometry: SCNGeometry, _ material: SCNMaterial, at p: SCNVector3,
                     euler: SCNVector3 = SCNVector3Zero) -> SCNNode {
        geometry.materials = [material]
        let n = SCNNode(geometry: geometry)
        n.position = p
        n.eulerAngles = euler
        n.castsShadow = true
        return n
    }

    static func box(_ w: Float, _ h: Float, _ l: Float, chamfer: Float = 0.01) -> SCNBox {
        SCNBox(width: CGFloat(w), height: CGFloat(h), length: CGFloat(l), chamferRadius: CGFloat(chamfer))
    }

    // MARK: Cabin

    /// The z of the front wall's outer face, and the x of the side walls' outer faces.
    static func faces(_ theme: CabinTheme) -> (front: Float, side: Float) {
        theme.walls == .logs ? (depth / 2 + logRadius, width / 2 + logRadius)
            : (depth / 2 + stoneThickness / 2, width / 2 + stoneThickness / 2)
    }

    static var ridgeY: Float { wallTop + (depth / 2) * tan(pitch) + 0.08 }

    /// Node names the village looks up: taps on these open the cottage; the door swings on entry.
    static let tappable: Set<String> = ["cabin", "signpost", "landmark"]
    static let doorName = "door", roomLightName = "roomLight"
    /// Interior nodes are lit by the room light alone; it leaves the outside walls and the meadow alone.
    static let roomCategory = 2

    static func cabin(theme: CabinTheme, dusk: Bool, _ rng: inout Lcg) -> SCNNode {
        let cabin = SCNNode()
        cabin.name = "cabin"
        let w = width, d = depth
        let stone = textured("stone", repeats: (4, 0.6))
        let trim = textured("logs", repeats: (1, 3), tint: theme.walls == .logs ? theme.wallTint
                            : Scene3DPalette.naturalWood.withBrightness(0.7), rotate: true)

        // Stone footing.
        cabin.addChildNode(node(box(w + 0.5, footing, d + 0.5, chamfer: 0.04), stone,
                                at: SCNVector3(0, footing / 2, 0)))
        switch theme.walls {
        case .logs: logWalls(cabin, theme: theme, &rng)
        case .stone: stoneWalls(cabin, theme: theme)
        }

        // Roof: two slabs meeting at a ridge along x. A sagging roof drops the front side a little.
        let overhang: Float = 0.6
        let run = d / 2 + overhang
        let slope = run / cos(pitch)
        let shingles = textured("shingles", repeats: ((w + 1.4) / 1.6, slope / 1.6), tint: theme.roofTint,
                                roughness: 0.92)
        let thick = theme.roofThickness
        for side: Float in [1, -1] {
            let sag = side > 0 ? theme.roofSag : 0
            let p = pitch + sag
            let slab = node(box(w + 1.4, thick, slope, chamfer: min(0.06, thick / 3)), shingles,
                            at: SCNVector3(0, ridgeY - (run / 2) * tan(p) + thick / 2, side * run / 2),
                            euler: SCNVector3(side * p, 0, sag * 0.6))
            // Fascia boards along the eave.
            slab.addChildNode(node(box(w + 1.45, thick + 0.1, 0.08), trim,
                                   at: SCNVector3(0, -0.02, side * slope / 2)))
            if side > 0 && theme.extras.contains(.roofHole) {
                let hole = plain(Scene3DPalette.darkInterior, roughness: 1, emission: theme.windowGlow,
                                 emissionIntensity: dusk ? 0.35 : 0.18)
                slab.addChildNode(node(box(2.0, thick + 0.02, 1.5), hole, at: SCNVector3(-1.2, 0.01, 0.1)))
                // Bare rafters across the gap, and loose shingle boards.
                let rafter = textured("logs", repeats: (1, 0.3), tint: Scene3DPalette.naturalWood.withBrightness(0.8))
                for x: Float in [-1.75, -1.2, -0.65] {
                    slab.addChildNode(node(box(0.1, 0.12, 1.6), rafter, at: SCNVector3(x, 0.02, 0.1)))
                }
                let board = textured("logs", repeats: (1.5, 0.3), tint: theme.wallTint.withBrightness(1.6))
                let broken: [(Float, Float)] = [(-2.1, 0.35), (-0.4, -0.5)]
                for (x, yaw) in broken {
                    slab.addChildNode(node(box(0.16, 0.05, 1.3), board, at: SCNVector3(x, thick / 2 + 0.05, 0.1),
                                           euler: SCNVector3(0.1, yaw, 0.15)))
                }
            }
            cabin.addChildNode(slab)
        }
        cabin.addChildNode(node(SCNCylinder(radius: CGFloat(0.09 + thick / 3), height: CGFloat(w + 1.5)), trim,
                                at: SCNVector3(0, ridgeY + thick * 0.7, 0), euler: SCNVector3(0, 0, Float.pi / 2)))

        // Chimney through the back slope.
        if theme.extras.contains(.smoke) || theme.walls == .stone || theme.wear > 0 {
            let chimneyTop = ridgeY + 1.0
            cabin.addChildNode(node(box(0.9, chimneyTop, 0.9, chamfer: 0.03), textured("stone", repeats: (1, 3)),
                                    at: SCNVector3(w / 2 - 1.1, chimneyTop / 2, -0.8)))
            if theme.extras.contains(.smoke) {
                let puff = SCNNode()
                puff.position = SCNVector3(w / 2 - 1.1, chimneyTop + 0.1, -0.8)
                puff.addParticleSystem(smoke(dusk: dusk))
                cabin.addChildNode(puff)
            }
        }

        let front = faces(theme).front
        if theme.porch {
            porch(cabin, theme: theme, front: front, shingles: shingles, stone: stone)
        } else {
            // A small door hood and a stone step instead of a porch.
            cabin.addChildNode(node(box(1.7, 0.12, 0.8), shingles, at: SCNVector3(doorX, footing + 2.35, front + 0.35),
                                    euler: SCNVector3(0.35, 0, 0)))
            cabin.addChildNode(node(box(1.5, 0.2, 0.6, chamfer: 0.03), stone, at: SCNVector3(doorX, 0.1, front + 0.35)))
        }

        // Door: planks hung over a real doorway; ajar onto the dark room when abandoned.
        let doorFace = front + 0.02
        let jamb = textured("logs", repeats: (0.3, 1.2), tint: Scene3DPalette.naturalWood.withBrightness(0.6), rotate: true)
        for x in [doorX - doorHalf - 0.05, doorX + doorHalf + 0.05] {
            cabin.addChildNode(node(box(0.1, doorTop, 0.12), jamb, at: SCNVector3(x, footing + doorTop / 2, doorFace)))
        }
        cabin.addChildNode(node(box(doorHalf * 2 + 0.2, 0.12, 0.14), jamb,
                                at: SCNVector3(doorX, footing + doorTop + 0.06, doorFace)))
        let hinge = SCNNode()
        hinge.name = doorName
        hinge.position = SCNVector3(doorX - doorHalf, footing + doorTop / 2, doorFace + 0.06)
        let swing: Float = theme.doorAjar ? -0.55 : 0
        hinge.eulerAngles = SCNVector3(0, swing, 0)
        hinge.addChildNode(node(box(doorHalf * 2, doorTop - 0.04, 0.08),
                                textured("logs", repeats: (0.6, 1.4), tint: theme.wallTint.withBrightness(0.6),
                                         rotate: true), at: SCNVector3(doorHalf, 0, 0)))
        cabin.addChildNode(hinge)
        cabin.addChildNode(room(theme: theme, dusk: dusk, &rng))

        // A window beside the door and one on the gable end.
        let side = faces(theme).side
        let windows: [(Float, Float, Float)] = [(1.4, doorFace, 0), (side + 0.02, 0.2, Float.pi / 2)]
        for (x, z, yaw) in windows {
            cabin.addChildNode(window(theme: theme, dusk: dusk, at: SCNVector3(x, footing + 1.35, z), yaw: yaw, &rng))
        }
        return cabin
    }

    /// The room behind the door: a plank floor and back wall, a rug, a bookshelf facing the doorway and, in kept
    /// cabins, a hanging lamp. Its own light (off until you walk in, on at dusk in lit cabins) touches only the room.
    static func room(theme: CabinTheme, dusk: Bool, _ rng: inout Lcg) -> SCNNode {
        let room = SCNNode()
        let wall: Float = theme.walls == .logs ? logRadius : stoneThickness / 2
        let back = -depth / 2 + wall, inside = width - wall * 2 - 0.1
        let planks = textured("logs", repeats: (4, 1.5), tint: Scene3DPalette.naturalWood.withBrightness(0.75))
        room.addChildNode(node(box(inside, 0.04, depth - wall * 2 - 0.1), planks, at: SCNVector3(0, footing + 0.02, 0)))
        let panel = textured("logs", repeats: (1, 3), tint: Scene3DPalette.naturalWood.withBrightness(0.7), rotate: true)
        room.addChildNode(node(box(inside, wallTop - footing, 0.04), panel,
                               at: SCNVector3(0, (footing + wallTop) / 2, back + 0.04)))
        room.addChildNode(node(box(1.7, 0.012, 1.2, chamfer: 0), plain(Scene3DPalette.rug, roughness: 1),
                               at: SCNVector3(doorX, footing + 0.046, -0.1)))

        // Bookshelf straight through the doorway.
        let shelfZ = back + 0.25
        let wood = textured("logs", repeats: (1, 0.4), tint: Scene3DPalette.naturalWood.withBrightness(0.55))
        for x in [doorX - 0.82, doorX + 0.82] {
            room.addChildNode(node(box(0.06, 2.0, 0.34), wood, at: SCNVector3(x, footing + 1.0, shelfZ)))
        }
        for level in 0..<4 {
            let y = footing + 0.1 + Float(level) * 0.6
            room.addChildNode(node(box(1.7, 0.05, 0.34), wood, at: SCNVector3(doorX, y, shelfZ)))
            guard level < 3 else { continue }
            var x = doorX - 0.76
            while x < doorX + 0.72 {
                let thick = 0.05 + 0.04 * rng.unit(), tall = 0.3 + 0.16 * rng.unit()
                let ink = Scene3DPalette.bookSpines[Int(rng.unit() * 4) % 4].withBrightness(0.8 + 0.4 * CGFloat(rng.unit()))
                let lean: Float = rng.unit() > 0.9 ? 0.18 : 0
                room.addChildNode(node(box(thick, tall, 0.24, chamfer: 0.004), plain(ink, roughness: 0.7),
                                       at: SCNVector3(x + thick / 2, y + 0.025 + tall / 2, shelfZ),
                                       euler: SCNVector3(0, 0, lean)))
                x += thick + 0.006 + (rng.unit() > 0.85 ? 0.08 : 0)
            }
        }
        if theme.windows == .lit {
            let lampX = doorX + 1.1
            room.addChildNode(node(SCNCylinder(radius: 0.008, height: 0.7), plain(Scene3DPalette.darkInterior),
                                   at: SCNVector3(lampX, wallTop - 0.35, -0.3)))
            room.addChildNode(node(SCNSphere(radius: 0.09),
                                   plain(theme.windowGlow, roughness: 0.3, emission: theme.windowGlow, emissionIntensity: 0.8),
                                   at: SCNVector3(lampX, wallTop - 0.74, -0.3)))
        }
        room.enumerateHierarchy { n, _ in n.categoryBitMask = roomCategory }

        let light = SCNLight()
        light.type = .omni
        light.color = theme.windowGlow
        light.intensity = roomBaseline(theme, dusk: dusk)
        light.attenuationStartDistance = 0.5
        light.attenuationEndDistance = 4.5
        light.categoryBitMask = roomCategory
        let bulb = SCNNode()
        bulb.name = roomLightName
        bulb.light = light
        bulb.position = SCNVector3(doorX + 0.4, footing + 1.9, -0.3)
        room.addChildNode(bulb)
        return room
    }

    /// The room light before anyone walks in: on at dusk in kept cabins, otherwise off.
    static func roomBaseline(_ theme: CabinTheme, dusk: Bool) -> CGFloat {
        theme.windows == .lit && dusk ? 60 : 0
    }

    /// The room light once the door is open: warm in kept cabins, red at Horror, nothing at Mystery.
    static func roomEntered(_ theme: CabinTheme, dusk: Bool) -> CGFloat {
        switch theme.windows {
        case .lit: dusk ? 85 : 120
        case .boardedGlowing: dusk ? 70 : 90
        case .boarded: 0
        }
    }

    static func logWalls(_ cabin: SCNNode, theme: CabinTheme, _ rng: inout Lcg) {
        let r = logRadius, s = rowStep, w = width, d = depth
        let logs = textured("logs", repeats: (1, 3), tint: theme.wallTint, rotate: true)
        let ends = textured("logs", repeats: (0.4, 0.4), tint: theme.wallTint.withBrightness(0.85))

        func log(length: Float, at p: SCNVector3, alongX: Bool) {
            let cyl = SCNCylinder(radius: CGFloat(r * (0.94 + 0.12 * rng.unit())), height: CGFloat(length))
            cyl.radialSegmentCount = 20
            cyl.materials = [logs, ends, ends]
            let n = SCNNode(geometry: cyl)
            n.position = p
            let lean = (rng.unit() - 0.5) * theme.wear
            n.eulerAngles = alongX ? SCNVector3(lean, 0, .pi / 2) : SCNVector3(.pi / 2, 0, lean)
            n.castsShadow = true
            cabin.addChildNode(n)
        }

        // Front and back logs run along x, side logs along z, half a row apart so the corners interlock.
        for i in 0..<logRows {
            let y = footing + r + Float(i) * s
            if y < footing + doorTop {
                // Two logs either side of the doorway.
                let left = -(w + 0.8) / 2, right = (w + 0.8) / 2
                let gapL = doorX - doorHalf, gapR = doorX + doorHalf
                log(length: gapL - left, at: SCNVector3((left + gapL) / 2, y, d / 2), alongX: true)
                log(length: right - gapR, at: SCNVector3((gapR + right) / 2, y, d / 2), alongX: true)
            } else {
                log(length: w + 0.8, at: SCNVector3(0, y, d / 2), alongX: true)
            }
            log(length: w + 0.8, at: SCNVector3(0, y, -d / 2), alongX: true)
            log(length: d + 0.8, at: SCNVector3(w / 2, y + s / 2, 0), alongX: false)
            log(length: d + 0.8, at: SCNVector3(-w / 2, y + s / 2, 0), alongX: false)
        }
        // Gables: side logs that shorten under the roof.
        var k: Float = 1
        while true {
            let half = d / 2 + 0.05 - (k * s) / tan(pitch)
            if half < 0.3 { break }
            let y = wallTop + r + (k - 0.5) * s
            log(length: half * 2, at: SCNVector3(w / 2, y, 0), alongX: false)
            log(length: half * 2, at: SCNVector3(-w / 2, y, 0), alongX: false)
            k += 1
        }
    }

    static func stoneWalls(_ cabin: SCNNode, theme: CabinTheme) {
        let t = stoneThickness, w = width, d = depth
        let height = wallTop - footing
        let y = footing + height / 2
        let wall = textured("stone", repeats: (3, 1.2), tint: theme.wallTint)
        let end = textured("stone", repeats: (2.2, 1.2), tint: theme.wallTint)
        // Front wall in three pieces around the doorway.
        let left = -(w + t) / 2, right = (w + t) / 2, gapL = doorX - doorHalf, gapR = doorX + doorHalf
        cabin.addChildNode(node(box(gapL - left, height, t), wall, at: SCNVector3((left + gapL) / 2, y, d / 2)))
        cabin.addChildNode(node(box(right - gapR, height, t), wall, at: SCNVector3((gapR + right) / 2, y, d / 2)))
        let over = wallTop - (footing + doorTop)
        cabin.addChildNode(node(box(gapR - gapL, over, t), wall,
                                at: SCNVector3(doorX, footing + doorTop + over / 2, d / 2)))
        cabin.addChildNode(node(box(w + t, height, t), wall, at: SCNVector3(0, y, -d / 2)))
        cabin.addChildNode(node(box(t, height, d), end, at: SCNVector3(w / 2, y, 0)))
        cabin.addChildNode(node(box(t, height, d), end, at: SCNVector3(-w / 2, y, 0)))
        // Gable triangles, extruded through the wall's thickness.
        let rise = (d / 2) * tan(pitch)
        for x in [w / 2, -w / 2] {
            let path = UIBezierPath()
            path.move(to: CGPoint(x: CGFloat(-(d + t) / 2), y: 0))
            path.addLine(to: CGPoint(x: CGFloat((d + t) / 2), y: 0))
            path.addLine(to: CGPoint(x: 0, y: CGFloat(rise + 0.1)))
            path.close()
            let shape = SCNShape(path: path, extrusionDepth: CGFloat(t))
            cabin.addChildNode(node(shape, textured("stone", repeats: (1.6, 0.8), tint: theme.wallTint),
                                    at: SCNVector3(x, wallTop, 0), euler: SCNVector3(0, Float.pi / 2, 0)))
        }
        // Timber lintel over the door.
        cabin.addChildNode(node(box(1.5, 0.18, t + 0.06),
                                textured("logs", repeats: (1, 0.3), tint: Scene3DPalette.naturalWood.withBrightness(0.7)),
                                at: SCNVector3(doorX, footing + 2.15, d / 2)))
    }

    static func porch(_ cabin: SCNNode, theme: CabinTheme, front: Float, shingles: SCNMaterial, stone: SCNMaterial) {
        let w = width
        let wood = theme.walls == .logs ? theme.wallTint : Scene3DPalette.naturalWood
        let logs = textured("logs", repeats: (1, 3), tint: wood, rotate: true)
        cabin.addChildNode(node(box(w, 0.12, 1.6), textured("logs", repeats: (3, 1), tint: wood),
                                at: SCNVector3(0, footing - 0.04, front + 0.8)))
        for (i, x) in [-w / 2 + 0.25, w / 2 - 0.25].enumerated() {
            let leaning = theme.wear > 0 && i == 1
            let lean: (Float, Float) = leaning ? (theme.wear * 2.4, -theme.wear * 2) : (0, 0)
            cabin.addChildNode(node(SCNCylinder(radius: 0.09, height: 2.2), logs,
                                    at: SCNVector3(x, footing + 1.1, front + 1.45),
                                    euler: SCNVector3(lean.0, 0, lean.1)))
        }
        cabin.addChildNode(node(box(w + 0.3, 0.1, 1.9), shingles, at: SCNVector3(0, footing + 2.38, front + 0.85),
                                euler: SCNVector3(0.22 + theme.roofSag, 0, 0)))
        for step in 0..<2 {
            cabin.addChildNode(node(box(1.4, 0.16, 0.4, chamfer: 0.02), stone,
                                    at: SCNVector3(doorX, 0.08 + Float(step) * 0.16, front + 1.8 - Float(step) * 0.3)))
        }
    }

    static func window(theme: CabinTheme, dusk: Bool, at p: SCNVector3, yaw: Float, _ rng: inout Lcg) -> SCNNode {
        let n = SCNNode()
        n.position = p
        n.eulerAngles = SCNVector3(0, yaw, 0)
        let frameTint = theme.walls == .logs ? theme.wallTint : Scene3DPalette.naturalWood
        let frame = textured("logs", repeats: (0.5, 0.5), tint: frameTint.withBrightness(0.75))
        n.addChildNode(node(box(1.15, 1.05, 0.08), frame, at: SCNVector3Zero))
        let glass: SCNMaterial
        switch theme.windows {
        case .boarded: glass = plain(Scene3DPalette.darkInterior, roughness: 0.4)
        case .boardedGlowing:
            glass = plain(Scene3DPalette.darkInterior, roughness: 0.4, emission: theme.windowGlow,
                          emissionIntensity: dusk ? 1.4 : 0.9)
        case .lit:
            glass = dusk ? plain(theme.windowGlow, roughness: 0.3, emission: theme.windowGlow, emissionIntensity: 1.1)
                : plain(Scene3DPalette.glassDay, roughness: 0.08)
        }
        n.addChildNode(node(box(0.92, 0.82, 0.03, chamfer: 0), glass, at: SCNVector3(0, 0, 0.04)))
        n.addChildNode(node(box(0.05, 0.82, 0.05, chamfer: 0), frame, at: SCNVector3(0, 0, 0.06)))
        n.addChildNode(node(box(0.92, 0.05, 0.05, chamfer: 0), frame, at: SCNVector3(0, 0, 0.06)))

        if theme.windows != .lit {
            let board = textured("logs", repeats: (1.5, 0.3), tint: theme.wallTint.withBrightness(0.85))
            let boards: [(Float, Float)] = [(0.25, 0.12), (-0.05, -0.18), (-0.3, 0.06)]
            for (y, tilt) in boards {
                n.addChildNode(node(box(1.35, 0.16, 0.04, chamfer: 0.005), board, at: SCNVector3(0, y, 0.1),
                                    euler: SCNVector3(0, 0, tilt + (rng.unit() - 0.5) * 0.08)))
            }
        } else if theme.extras.contains(.flowerBoxes) {
            n.addChildNode(node(box(1.2, 0.22, 0.3, chamfer: 0.02),
                                textured("logs", repeats: (1.2, 0.3), tint: frameTint.withBrightness(0.7)),
                                at: SCNVector3(0, -0.66, 0.18)))
            for i in 0..<16 {
                let petal = plain(Scene3DPalette.petals[i % Scene3DPalette.petals.count], roughness: 0.7)
                n.addChildNode(node(SCNSphere(radius: CGFloat(0.06 + 0.03 * rng.unit())), petal,
                                    at: SCNVector3(-0.5 + Float(i) / 15, -0.5 + 0.08 * rng.unit(),
                                                   0.12 + 0.12 * rng.unit())))
            }
        }
        return n
    }

    // MARK: Particles

    static func smoke(dusk: Bool) -> SCNParticleSystem {
        let ps = SCNParticleSystem()
        ps.particleImage = softDot()
        ps.birthRate = 14
        ps.particleLifeSpan = 4
        ps.particleLifeSpanVariation = 1
        ps.particleSize = 0.35
        ps.particleSizeVariation = 0.15
        ps.particleVelocity = 0.5
        ps.spreadingAngle = 12
        ps.acceleration = SCNVector3(0.25, 0.2, 0)
        ps.particleColor = Scene3DPalette.smoke.withAlphaComponent(dusk ? 0.25 : 0.45)
        ps.blendMode = .alpha
        ps.isLightingEnabled = false
        let grow = CABasicAnimation(keyPath: "size")
        grow.fromValue = 0.3
        grow.toValue = 1.4
        ps.propertyControllers = [
            .size: SCNParticlePropertyController(animation: grow),
            .opacity: SCNParticlePropertyController(animation: fadeInOut()),
        ]
        ps.warmupDuration = 4
        return ps
    }

    static func fireflies(dusk: Bool) -> SCNParticleSystem {
        let ps = SCNParticleSystem()
        ps.particleImage = softDot()
        ps.emitterShape = SCNBox(width: 14, height: 2.4, length: 9, chamferRadius: 0)
        ps.birthLocation = .volume
        ps.birthRate = 7
        ps.particleLifeSpan = 6
        ps.particleLifeSpanVariation = 2
        ps.particleSize = 0.07
        ps.particleVelocity = 0.15
        ps.particleVelocityVariation = 0.1
        ps.spreadingAngle = 180
        ps.particleColor = Scene3DPalette.firefly.withAlphaComponent(dusk ? 1 : 0.35)
        ps.blendMode = .additive
        ps.isLightingEnabled = false
        ps.propertyControllers = [.opacity: SCNParticlePropertyController(animation: fadeInOut())]
        ps.warmupDuration = 6
        return ps
    }

    static func fadeInOut() -> CAKeyframeAnimation {
        let fade = CAKeyframeAnimation()
        fade.values = [0.0, 1.0, 1.0, 0.0]
        fade.keyTimes = [0, 0.2, 0.7, 1]
        return fade
    }

    static func softDot() -> UIImage {
        UIGraphicsImageRenderer(size: CGSize(width: 64, height: 64)).image { ctx in
            let colors = [UIColor.white.cgColor, UIColor.white.withAlphaComponent(0).cgColor] as CFArray
            let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0, 1])!
            ctx.cgContext.drawRadialGradient(gradient, startCenter: CGPoint(x: 32, y: 32), startRadius: 0,
                                             endCenter: CGPoint(x: 32, y: 32), endRadius: 32, options: [])
        }
    }

    // MARK: Surroundings

    static func ground(_ theme: CabinTheme) -> SCNNode {
        let n = node(SCNPlane(width: 90, height: 90),
                     textured("grass", repeats: (36, 36), tint: theme.grassTint, roughness: 0.95),
                     at: SCNVector3Zero, euler: SCNVector3(-Float.pi / 2, 0, 0))
        n.castsShadow = false
        return n
    }

    /// Stepping stones from the door toward the viewer.
    static func path(_ root: SCNNode, _ rng: inout Lcg) {
        let stone = textured("stone", repeats: (0.6, 0.6))
        let startX = doorX, startZ = depth / 2 + 2.4
        let endX: Float = 3.6, endZ: Float = 10.2
        let count = 11
        for i in 0..<count {
            let t = Float(i) / Float(count - 1)
            let flag = SCNCylinder(radius: CGFloat(0.27 + 0.08 * rng.unit()), height: 0.06)
            flag.radialSegmentCount = 9
            let x = startX + (endX - startX) * t + (rng.unit() - 0.5) * 0.3
            let z = startZ + (endZ - startZ) * t
            root.addChildNode(node(flag, stone, at: SCNVector3(x, 0.02, z), euler: SCNVector3(0, rng.unit() * 3, 0)))
        }
    }

    static let treeSpots: [(Float, Float, Float)] = [
        (-7, -5, 1.2), (-4.5, -8, 1.5), (-1, -9.5, 1.3), (3, -8.5, 1.6), (6.5, -6, 1.3), (9, -2, 1.1), (-9, 0, 1.4),
        (-10, -9, 1.7), (8.5, -11, 1.8), (12, -6, 1.5), (-6.5, 4, 1.0),
    ]

    static func trees(_ root: SCNNode, theme: CabinTheme, _ rng: inout Lcg) {
        let bark = textured("logs", repeats: (1, 2), tint: Scene3DPalette.deadWood, rotate: true)
        for (x, z, scale) in treeSpots {
            let tree: SCNNode
            switch theme.trees {
            case .pine:
                let shade = 0.8 + 0.4 * CGFloat(rng.unit())
                let base = theme.overcast ? Scene3DPalette.pineNeedles.withBrightness(0.7) : Scene3DPalette.pineNeedles
                tree = pine(plain(base.withBrightness(shade), roughness: 0.95), bark: bark, &rng)
            case .birch: tree = birch(&rng)
            case .dead: tree = deadTree(&rng)
            }
            tree.position = SCNVector3(x + rng.unit(), 0, z + rng.unit())
            tree.scale = SCNVector3(scale, scale * (0.9 + 0.3 * rng.unit()), scale)
            tree.eulerAngles = SCNVector3(0, rng.unit() * 6.28, 0)
            root.addChildNode(tree)
        }
        if theme.extras.contains(.deadTree) && theme.trees != .dead {
            let dead = deadTree(&rng)
            dead.position = SCNVector3(-4.6, 0, 2.2)
            root.addChildNode(dead)
        }
    }

    /// A pine of seven irregular tiers; the low facet count and random turns keep the tiers from matching.
    static func pine(_ needles: SCNMaterial, bark: SCNMaterial, _ rng: inout Lcg) -> SCNNode {
        let tree = SCNNode()
        tree.addChildNode(node(SCNCylinder(radius: 0.16, height: 1.6), bark, at: SCNVector3(0, 0.8, 0)))
        let tiers = 7
        for i in 0..<tiers {
            let t = Float(i) / Float(tiers - 1)
            let height = 0.9 + 0.35 * (1 - t)
            let cone = SCNCone(topRadius: 0, bottomRadius: CGFloat(1.5 * (1 - t) + 0.25 + 0.15 * rng.unit()),
                               height: CGFloat(height))
            cone.radialSegmentCount = 9
            tree.addChildNode(node(cone, needles,
                                   at: SCNVector3((rng.unit() - 0.5) * 0.15, 1.2 + t * 3.5 + height / 2,
                                                  (rng.unit() - 0.5) * 0.15),
                                   euler: SCNVector3((rng.unit() - 0.5) * 0.12, rng.unit() * 6.28,
                                                     (rng.unit() - 0.5) * 0.12)))
        }
        return tree.flattenedClone()
    }

    /// A birch: a slim white trunk with dark bands, two forks, and loose clusters of small leaves.
    static func birch(_ rng: inout Lcg) -> SCNNode {
        let tree = SCNNode()
        let bark = SCNMaterial()
        bark.lightingModel = .physicallyBased
        bark.diffuse.contents = birchBark()
        bark.diffuse.wrapS = .repeat
        bark.diffuse.wrapT = .repeat
        bark.roughness.contents = 0.8
        let lean = (rng.unit() - 0.5) * 0.12
        let trunk = SCNCylinder(radius: 0.1, height: 5.2)
        trunk.radialSegmentCount = 10
        tree.addChildNode(node(trunk, bark, at: SCNVector3(0, 2.6, 0), euler: SCNVector3(0, 0, lean)))
        for (y, yaw) in [(Float(3.4), rng.unit() * 6.28), (Float(4.1), rng.unit() * 6.28)] {
            let fork = SCNNode()
            fork.position = SCNVector3(-lean * y, y, 0)
            fork.eulerAngles = SCNVector3(0, yaw, 0.55)
            fork.addChildNode(node(SCNCylinder(radius: 0.045, height: 1.6), bark, at: SCNVector3(0, 0.8, 0)))
            tree.addChildNode(fork)
        }
        // Leaves: seven loose clumps of small round tufts, each tuft a slightly different green-gold.
        for _ in 0..<7 {
            let a = rng.unit() * 6.28, r = 0.4 + rng.unit() * 0.9
            let centre = SCNVector3(cos(a) * r - lean * 4, 3.5 + rng.unit() * 2.2, sin(a) * r)
            for _ in 0..<6 {
                let shade = 0.6 + 0.35 * CGFloat(rng.unit())
                let ball = SCNSphere(radius: CGFloat(0.16 + 0.14 * rng.unit()))
                ball.segmentCount = 8
                tree.addChildNode(node(ball, plain(Scene3DPalette.birchLeaves.withBrightness(shade), roughness: 0.9),
                                       at: SCNVector3(centre.x + (rng.unit() - 0.5) * 0.7,
                                                      centre.y + (rng.unit() - 0.5) * 0.5,
                                                      centre.z + (rng.unit() - 0.5) * 0.7)))
            }
        }
        return tree.flattenedClone()
    }

    /// White bark with short dark horizontal marks, tiled up the trunk.
    private static var birchImage: UIImage?
    static func birchBark() -> UIImage {
        if let birchImage { return birchImage }
        var rng = Lcg(seed: 3)
        let size = CGSize(width: 128, height: 512)
        let image = UIGraphicsImageRenderer(size: size).image { ctx in
            Scene3DPalette.birchBark.setFill()
            ctx.fill(CGRect(origin: .zero, size: size))
            for _ in 0..<70 {
                Scene3DPalette.darkInterior.withAlphaComponent(0.55 + 0.4 * CGFloat(rng.unit())).setFill()
                let w = 8 + CGFloat(rng.unit()) * 40, h = 2 + CGFloat(rng.unit()) * 5
                ctx.fill(CGRect(x: CGFloat(rng.unit()) * size.width - w / 2, y: CGFloat(rng.unit()) * size.height,
                                width: w, height: h))
            }
        }
        birchImage = image
        return image
    }

    static func deadTree(_ rng: inout Lcg) -> SCNNode {
        let dead = SCNNode()
        let grey = textured("logs", repeats: (1, 2), tint: Scene3DPalette.deadWood, rotate: true)
        dead.addChildNode(node(SCNCone(topRadius: 0.06, bottomRadius: 0.22, height: 5.2), grey,
                               at: SCNVector3(0, 2.6, 0), euler: SCNVector3(0.05, 0, 0.08)))
        for i in 0..<5 {
            let branch = SCNNode()
            branch.position = SCNVector3(0, 2.2 + Float(i) * 0.55, 0)
            branch.eulerAngles = SCNVector3(0, Float(i) * 2.3 + rng.unit(), 0.7 + rng.unit() * 0.4)
            let length = 1.8 - Float(i) * 0.22
            branch.addChildNode(node(SCNCone(topRadius: 0.02, bottomRadius: 0.07, height: CGFloat(length)), grey,
                                     at: SCNVector3(0, length / 2, 0)))
            dead.addChildNode(branch)
        }
        return dead.flattenedClone()
    }

    /// Grass tufts in the foreground, boulders, and bushes along the cabin.
    static func plants(_ root: SCNNode, theme: CabinTheme, _ rng: inout Lcg) {
        let tufts = SCNNode()
        let blade = plain(theme.blade, roughness: 0.9)
        for _ in 0..<46 {
            let cx = -5 + rng.unit() * 14, cz = 3.5 + rng.unit() * 7.5
            for _ in 0..<6 {
                let h = 0.3 + rng.unit() * 0.35
                let cone = SCNCone(topRadius: 0, bottomRadius: 0.035, height: CGFloat(h))
                cone.radialSegmentCount = 4
                tufts.addChildNode(node(cone, blade,
                                        at: SCNVector3(cx + (rng.unit() - 0.5) * 0.25, h / 2,
                                                       cz + (rng.unit() - 0.5) * 0.25),
                                        euler: SCNVector3((rng.unit() - 0.5) * 0.6, 0, (rng.unit() - 0.5) * 0.6)))
            }
        }
        let flat = tufts.flattenedClone()
        flat.castsShadow = false
        root.addChildNode(flat)

        let rock = textured("stone", repeats: (1, 1))
        let boulders: [(Float, Float, Float)] = [(4.8, 3.4, 0.55), (-3.2, 5.6, 0.4), (5.6, -1.6, 0.7)]
        for (x, z, size) in boulders {
            let boulder = node(SCNSphere(radius: CGFloat(size)), rock, at: SCNVector3(x, size * 0.35, z))
            boulder.scale = SCNVector3(1.3, 0.7, 1)
            root.addChildNode(boulder)
        }

        guard theme.extras.contains(.bushes) else { return }
        let leaf = plain(Scene3DPalette.bush, roughness: 0.95)
        let front = faces(theme).front
        let row = front + 0.4
        var spots: [(Float, Float)] = [(3.6, -0.5)]
        if theme.porch {
            spots += [(-3.4, row), (3.4, row + 0.1)]
        } else {
            spots += [(0.6, row), (2.6, row), (-2.6, row)]
        }
        for (x, z) in spots {
            for _ in 0..<3 {
                let ball = SCNSphere(radius: CGFloat(0.35 + 0.2 * rng.unit()))
                ball.segmentCount = 10
                let n = node(ball, leaf, at: SCNVector3(x + (rng.unit() - 0.5) * 0.7, 0.3, z + (rng.unit() - 0.5) * 0.4))
                n.scale = SCNVector3(1, 0.75, 1)
                root.addChildNode(n)
            }
        }
    }

    // MARK: Genre extras

    static func extras(_ root: SCNNode, theme: CabinTheme, dusk: Bool, _ rng: inout Lcg) {
        let front = faces(theme).front
        let e = theme.extras

        if e.contains(.fairyLights) {
            // A sagging string of bulbs along the porch eave.
            let bulb = plain(Scene3DPalette.fairyBulb, roughness: 0.3, emission: Scene3DPalette.fairyBulb,
                             emissionIntensity: dusk ? 2.0 : 0.6)
            let span = width - 0.5
            for i in 0..<19 {
                let t = Float(i) / 18
                let x = -span / 2 + span * t
                let sag = 0.22 * (1 - (2 * t - 1) * (2 * t - 1))
                root.addChildNode(node(SCNSphere(radius: 0.05), bulb,
                                       at: SCNVector3(x, footing + 2.1 - sag, front + 1.72)))
            }
        }
        if e.contains(.fireflies) {
            let swarm = SCNNode()
            swarm.position = SCNVector3(1, 1.4, 3.5)
            swarm.addParticleSystem(fireflies(dusk: dusk))
            root.addChildNode(swarm)
        }
        if e.contains(.mushrooms) {
            let cap = plain(Scene3DPalette.mushroomCap, roughness: 0.6)
            let stem = plain(Scene3DPalette.mushroomStem, roughness: 0.8)
            for i in 0..<8 {
                let a = Float(i) / 8 * 6.28 + rng.unit() * 0.4
                let x = -3.6 + cos(a) * 1.0, z = 4.6 + sin(a) * 0.8
                let h = 0.16 + rng.unit() * 0.1
                root.addChildNode(node(SCNCylinder(radius: 0.045, height: CGFloat(h)), stem,
                                       at: SCNVector3(x, h / 2, z)))
                let top = node(SCNSphere(radius: CGFloat(0.1 + rng.unit() * 0.06)), cap, at: SCNVector3(x, h, z))
                top.scale = SCNVector3(1, 0.55, 1)
                root.addChildNode(top)
            }
        }
        if e.contains(.tower) || e.contains(.observatory) {
            let landmark = SCNNode()
            landmark.name = "landmark"
            root.addChildNode(landmark)
            if e.contains(.tower) { tower(landmark, theme: theme, dusk: dusk) }
            if e.contains(.observatory) { observatory(landmark, theme: theme, dusk: dusk) }
        }
        if e.contains(.dish) {
            let metal = plain(Scene3DPalette.metal, roughness: 0.35, metalness: 0.8)
            root.addChildNode(node(SCNCylinder(radius: 0.07, height: 1.5), metal,
                                   at: SCNVector3(-1.4, ridgeY + 0.8, 0)))
            let dish = node(SCNCone(topRadius: 1.15, bottomRadius: 0.12, height: 0.5), metal,
                            at: SCNVector3(-1.4, ridgeY + 1.75, 0.15), euler: SCNVector3(0.75, 0.7, 0))
            dish.addChildNode(node(SCNCylinder(radius: 0.025, height: 0.9), metal, at: SCNVector3(0, 0.6, 0)))
            dish.addChildNode(node(SCNSphere(radius: 0.07),
                                   plain(theme.windowGlow, roughness: 0.3, emission: theme.windowGlow,
                                         emissionIntensity: dusk ? 2.2 : 1.0), at: SCNVector3(0, 1.05, 0)))
            root.addChildNode(dish)
        }
        if e.contains(.bench) {
            let wood = textured("logs", repeats: (1.2, 0.3), tint: Scene3DPalette.naturalWood.withBrightness(0.8))
            let z = front + 0.4
            root.addChildNode(node(box(1.4, 0.08, 0.42), wood, at: SCNVector3(1.45, footing + 0.48, z)))
            for x: Float in [0.85, 2.05] {
                root.addChildNode(node(box(0.08, 0.44, 0.38), wood, at: SCNVector3(x, footing + 0.24, z)))
            }
            for (i, spine) in Scene3DPalette.bookSpines.prefix(3).enumerated() {
                root.addChildNode(node(box(0.32, 0.06, 0.24), plain(spine, roughness: 0.7),
                                       at: SCNVector3(1.0, footing + 0.55 + Float(i) * 0.06, z),
                                       euler: SCNVector3(0, (rng.unit() - 0.5) * 0.5, 0)))
            }
        }
        if e.contains(.fence) {
            let rail = textured("logs", repeats: (2, 0.4), tint: Scene3DPalette.deadWood.withBrightness(1.3))
            let z: Float = 6.6
            let runs: [(Float, Float)] = [(-9, -0.4), (1.6, 10)]
            for (from, to) in runs {
                var x = from
                while x <= to {
                    root.addChildNode(node(box(0.14, 1.1, 0.14), rail,
                                           at: SCNVector3(x, 0.55, z + (rng.unit() - 0.5) * 0.1),
                                           euler: SCNVector3(0, 0, (rng.unit() - 0.5) * 0.06)))
                    x += 2.2
                }
                for y: Float in [0.45, 0.9] {
                    root.addChildNode(node(box(to - from, 0.08, 0.1), rail, at: SCNVector3((from + to) / 2, y, z)))
                }
            }
        }
    }

    /// A carved trail sign in the foreground beside the path, painted like the map's signboards, and low lanterns
    /// along the path. Abandoned cabins get a sign knocked crooked and no lanterns.
    static func signpost(_ root: SCNNode, theme: CabinTheme, dusk: Bool) {
        guard let genre = theme.sign else { return }
        let wood = textured("logs", repeats: (1, 1.5), tint: Scene3DPalette.naturalWood.withBrightness(0.65), rotate: true)
        let neglected = theme.wear > 0
        let post = SCNNode()
        post.name = "signpost"
        post.position = SCNVector3(3.05, 0, 7.5)
        post.eulerAngles = SCNVector3(neglected ? 0.1 : 0, 0.42, neglected ? -0.22 : 0)
        post.addChildNode(node(box(0.14, 1.7, 0.14), wood, at: SCNVector3(0, 0.85, 0)))
        let face = SCNMaterial()
        face.lightingModel = .physicallyBased
        face.diffuse.contents = signImage(genre)
        face.roughness.contents = 0.8
        face.multiply.contents = neglected ? UIColor(white: 0.62, alpha: 1) : UIColor.white
        let board = SCNBox(width: 1.7, height: 0.46, length: 0.07, chamferRadius: 0.015)
        board.materials = [face, wood, wood, wood, wood, wood]
        let plank = SCNNode(geometry: board)
        plank.position = SCNVector3(0, 1.38, 0.09)
        plank.castsShadow = true
        post.addChildNode(plank)
        root.addChildNode(post)

        guard theme.extras.contains(.pathLanterns) else { return }
        let glass = plain(Scene3DPalette.warmLamp, roughness: 0.3, emission: Scene3DPalette.warmLamp,
                          emissionIntensity: dusk ? 1.8 : 0)
        let dark = plain(Scene3DPalette.darkInterior, roughness: 0.6)
        let spots: [(Float, Float)] = [(-1.9, 5.6), (0.0, 7.2), (1.4, 9.3)]
        for (x, z) in spots {
            root.addChildNode(node(SCNCylinder(radius: 0.04, height: 0.75), dark, at: SCNVector3(x, 0.375, z)))
            root.addChildNode(node(box(0.18, 0.08, 0.18), dark, at: SCNVector3(x, 0.98, z)))
            root.addChildNode(node(box(0.14, 0.2, 0.14), glass, at: SCNVector3(x, 0.84, z)))
        }
    }

    /// The sign's face: an oat board with a routed charcoal line, the genre's blaze and its trail name.
    static func signImage(_ genre: Genre) -> UIImage {
        let size = CGSize(width: 1024, height: 277)
        let oat = UIColor(Theme.oat), charcoal = UIColor(Theme.charcoal), ink = UIColor(genre.blaze.ink)
        return UIGraphicsImageRenderer(size: size).image { ctx in
            let g = ctx.cgContext
            oat.setFill()
            g.fill(CGRect(origin: .zero, size: size))
            charcoal.setStroke()
            g.setLineWidth(7)
            g.stroke(CGRect(origin: .zero, size: size).insetBy(dx: 18, dy: 18))
            // Blaze.
            let mark = CGRect(x: 60, y: 88, width: 100, height: 100)
            ink.setFill()
            switch genre.blaze.mark {
            case .circle: g.fillEllipse(in: mark)
            case .square: g.fill(mark.insetBy(dx: 8, dy: 8))
            case .triangle:
                g.move(to: CGPoint(x: mark.midX, y: mark.minY))
                g.addLine(to: CGPoint(x: mark.maxX, y: mark.maxY))
                g.addLine(to: CGPoint(x: mark.minX, y: mark.maxY))
                g.fillPath()
            case .diamond:
                g.move(to: CGPoint(x: mark.midX, y: mark.minY))
                g.addLine(to: CGPoint(x: mark.maxX, y: mark.midY))
                g.addLine(to: CGPoint(x: mark.midX, y: mark.maxY))
                g.addLine(to: CGPoint(x: mark.minX, y: mark.midY))
                g.fillPath()
            case .bars:
                g.fill(CGRect(x: mark.minX, y: mark.minY + 10, width: mark.width, height: 34))
                g.fill(CGRect(x: mark.minX, y: mark.maxY - 44, width: mark.width, height: 34))
            }
            // Name, shrunk to fit the board.
            var font = PosterFont.uiFont(size: 150, weight: 800, relativeTo: .largeTitle)
            let room = size.width - 220
            var text = NSAttributedString(string: genre.trailName, attributes: [.font: font, .foregroundColor: charcoal])
            if text.size().width > room {
                font = font.withSize(font.pointSize * room / text.size().width)
                text = NSAttributedString(string: genre.trailName, attributes: [.font: font, .foregroundColor: charcoal])
            }
            let bounds = text.size()
            text.draw(at: CGPoint(x: 196, y: (size.height - bounds.height) / 2))
        }
    }

    /// A round stone tower behind the cabin's left end, with a slate cone roof and a marigold banner.
    static func tower(_ root: SCNNode, theme: CabinTheme, dusk: Bool) {
        let cx: Float = -width / 2 - 0.4, cz: Float = -1.4, radius: Float = 1.25, height: Float = 7.2
        let stone = textured("stone", repeats: (3, 3), tint: Scene3DPalette.oldStone.withBrightness(0.9))
        let body = SCNCylinder(radius: CGFloat(radius), height: CGFloat(height))
        body.radialSegmentCount = 24
        root.addChildNode(node(body, stone, at: SCNVector3(cx, height / 2, cz)))
        let roof = SCNCone(topRadius: 0, bottomRadius: CGFloat(radius + 0.35), height: 2.8)
        roof.radialSegmentCount = 24
        root.addChildNode(node(roof, textured("shingles", repeats: (3, 1.5), tint: theme.roofTint),
                               at: SCNVector3(cx, height + 1.4, cz)))
        root.addChildNode(node(SCNCylinder(radius: 0.045, height: 2.0),
                               plain(Scene3DPalette.deadWood, roughness: 0.6), at: SCNVector3(cx, height + 3.6, cz)))
        let flag = SCNPlane(width: 1.7, height: 0.85)
        let cloth = plain(Scene3DPalette.banner, roughness: 0.8)
        cloth.isDoubleSided = true
        root.addChildNode(node(flag, cloth, at: SCNVector3(cx + 0.8, height + 4.1, cz - 0.4), euler: SCNVector3(0, -0.5, -0.06)))
        // An arrow-slit window facing the viewer, lit at dusk.
        let a: Float = 0.75
        let slit = dusk ? plain(theme.windowGlow, roughness: 0.3, emission: theme.windowGlow, emissionIntensity: 1.2)
            : plain(Scene3DPalette.darkInterior)
        root.addChildNode(node(box(0.35, 0.9, 0.1), slit,
                               at: SCNVector3(cx + sin(a) * radius, height - 2, cz + cos(a) * radius),
                               euler: SCNVector3(0, a, 0)))
    }

    /// A domed observatory beside the cabin's right end, with a slit band and a glowing ring.
    static func observatory(_ root: SCNNode, theme: CabinTheme, dusk: Bool) {
        let cx: Float = width / 2 + 1.7, cz: Float = -1.6, radius: Float = 1.6, drum: Float = 2.4
        let metal = plain(Scene3DPalette.metal, roughness: 0.35, metalness: 0.85)
        let base = SCNCylinder(radius: CGFloat(radius), height: CGFloat(drum))
        base.radialSegmentCount = 32
        root.addChildNode(node(base, textured("stone", repeats: (4, 1), tint: Scene3DPalette.paleStone),
                               at: SCNVector3(cx, drum / 2, cz)))
        let dome = SCNSphere(radius: CGFloat(radius))
        dome.segmentCount = 40
        root.addChildNode(node(dome, metal, at: SCNVector3(cx, drum, cz)))
        let ring = SCNTorus(ringRadius: CGFloat(radius + 0.02), pipeRadius: 0.05)
        root.addChildNode(node(ring, plain(theme.windowGlow, roughness: 0.3, emission: theme.windowGlow,
                                           emissionIntensity: dusk ? 1.6 : 0.4), at: SCNVector3(cx, drum, cz)))
        // The slit: a dark band over the top of the dome, turned toward the viewer.
        let pivot = SCNNode()
        pivot.position = SCNVector3(cx, drum, cz)
        pivot.eulerAngles = SCNVector3(0, 0.45, 0)
        let band = SCNTube(innerRadius: CGFloat(radius - 0.02), outerRadius: CGFloat(radius + 0.03), height: 0.4)
        band.radialSegmentCount = 40
        pivot.addChildNode(node(band, plain(Scene3DPalette.darkInterior, roughness: 0.6), at: SCNVector3Zero,
                                euler: SCNVector3(0, 0, Float.pi / 2)))
        root.addChildNode(pivot)
    }

    // MARK: Light, sky and camera

    static func environment(_ scene: SCNScene, theme: CabinTheme, dusk: Bool, _ rng: inout Lcg) {
        let top = dusk ? theme.sky.duskTop : theme.sky.dayTop
        let horizon = dusk ? theme.sky.duskHorizon : theme.sky.dayHorizon
        let sky = skyImage(top: top, horizon: horizon, ground: theme.grassTint.withBrightness(dusk ? 0.2 : 0.45),
                           stars: theme.stars && dusk, &rng)
        scene.background.contents = sky
        scene.lightingEnvironment.contents = sky
        scene.lightingEnvironment.intensity = dusk ? 0.35 : (theme.overcast ? 0.9 : 1.2)
        let fog = dusk ? theme.fogDusk : theme.fogDay
        scene.fogStartDistance = fog.start
        scene.fogEndDistance = fog.end
        scene.fogDensityExponent = 1.4
        scene.fogColor = horizon
    }

    /// An equirectangular sky: `top` overhead fading to `horizon`, then `ground` below; stars if asked.
    static func skyImage(top: UIColor, horizon: UIColor, ground: UIColor, stars: Bool, _ rng: inout Lcg) -> UIImage {
        let size = CGSize(width: 2048, height: 1024)
        var dots: [(CGPoint, CGFloat, CGFloat)] = []
        if stars {
            for _ in 0..<1600 {
                // Denser overhead, thinning toward the horizon.
                let p = CGPoint(x: CGFloat(rng.unit()) * size.width, y: CGFloat(rng.unit() * rng.unit()) * 440)
                let bright = rng.unit() > 0.94
                dots.append((p, bright ? 1.1 : 0.45 + CGFloat(rng.unit()) * 0.4,
                             bright ? 0.95 : 0.25 + CGFloat(rng.unit()) * 0.55))
            }
        }
        return UIGraphicsImageRenderer(size: size).image { ctx in
            let colors = [top.cgColor, horizon.cgColor, horizon.cgColor, ground.cgColor] as CFArray
            let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors,
                                      locations: [0, 0.47, 0.5, 0.56])!
            ctx.cgContext.drawLinearGradient(gradient, start: .zero, end: CGPoint(x: 0, y: size.height), options: [])
            for (p, r, alpha) in dots {
                UIColor.white.withAlphaComponent(alpha).setFill()
                ctx.cgContext.fillEllipse(in: CGRect(x: p.x - r, y: p.y - r, width: r * 2, height: r * 2))
            }
        }
    }

    static func lights(_ root: SCNNode, theme: CabinTheme, dusk: Bool) {
        let sun = SCNLight()
        sun.type = .directional
        sun.castsShadow = true
        sun.shadowMode = .deferred
        sun.shadowSampleCount = 16
        sun.shadowRadius = theme.overcast ? 12 : 4
        sun.shadowMapSize = CGSize(width: 2048, height: 2048)
        sun.automaticallyAdjustsShadowProjection = true
        sun.shadowColor = UIColor.black.withAlphaComponent(theme.overcast ? 0.35 : 0.6)
        sun.color = dusk ? theme.sky.duskSun : (theme.overcast ? Scene3DPalette.sunOvercast : Scene3DPalette.sunDay)
        sun.intensity = dusk ? (theme.overcast ? 160 : 380) : (theme.overcast ? 650 : 1500)
        let sunNode = SCNNode()
        sunNode.light = sun
        sunNode.eulerAngles = SCNVector3(dusk ? -0.28 : -0.85, dusk ? 1.1 : 0.6, 0)
        root.addChildNode(sunNode)

        let fill = SCNLight()
        fill.type = .ambient
        fill.color = dusk ? Scene3DPalette.fillDusk : Scene3DPalette.fillDay
        fill.intensity = dusk ? 90 : 220
        let fillNode = SCNNode()
        fillNode.light = fill
        root.addChildNode(fillNode)

        // Window light spilling onto the porch: a soft downlight out from the window, aimed at the boards, so it
        // pools on the porch floor instead of washing the logs along the wall.
        let front = faces(theme).front
        if theme.windows == .boardedGlowing || (dusk && theme.windows == .lit) {
            let lamp = SCNLight()
            lamp.type = .spot
            lamp.color = theme.windowGlow
            lamp.intensity = theme.windows == .lit ? 160 : (dusk ? 110 : 80)
            lamp.spotInnerAngle = 30
            lamp.spotOuterAngle = 95
            lamp.attenuationStartDistance = 0.1
            lamp.attenuationEndDistance = 2.4
            lamp.attenuationFalloffExponent = 2
            let lampNode = SCNNode()
            lampNode.light = lamp
            lampNode.position = SCNVector3(1.4, footing + 1.3, front + 0.7)
            lampNode.look(at: SCNVector3(1.4, footing, front + 1.3))
            root.addChildNode(lampNode)
        }
        if theme.extras.contains(.fairyLights) && dusk {
            let glow = SCNLight()
            glow.type = .omni
            glow.color = Scene3DPalette.fairyBulb
            glow.intensity = 110
            glow.attenuationEndDistance = 4
            let n = SCNNode()
            n.light = glow
            n.position = SCNVector3(0, footing + 1.9, front + 1.8)
            root.addChildNode(n)
        }
        if theme.extras.contains(.lantern) {
            let lantern = SCNNode(geometry: {
                let box = SCNBox(width: 0.16, height: 0.24, length: 0.16, chamferRadius: 0.02)
                box.materials = [plain(Scene3DPalette.lantern, roughness: 0.4, emission: Scene3DPalette.lantern,
                                       emissionIntensity: dusk ? 1.6 : 0.3)]
                return box
            }())
            lantern.position = SCNVector3(-0.1, footing + 2.05, front + 0.25)
            let glow = SCNLight()
            glow.type = .omni
            glow.color = Scene3DPalette.lantern
            glow.intensity = dusk ? 200 : 30
            glow.attenuationStartDistance = 0.2
            glow.attenuationEndDistance = 3.2
            lantern.light = glow
            // A slow, uneven flicker.
            let flicker = CAKeyframeAnimation(keyPath: "intensity")
            let base: CGFloat = dusk ? 200 : 30
            flicker.values = [base, base * 0.75, base, base * 1.1, base * 0.8, base]
            flicker.keyTimes = [0, 0.18, 0.3, 0.55, 0.62, 1]
            flicker.duration = 2.9
            flicker.repeatCount = .infinity
            glow.addAnimation(SCNAnimation(caAnimation: flicker), forKey: "flicker")
            root.addChildNode(lantern)
        }
    }

    static func camera(theme: CabinTheme, dusk: Bool) -> SCNNode {
        let cam = SCNCamera()
        cam.projectionDirection = .horizontal
        cam.fieldOfView = fieldOfView
        cam.zNear = 0.1
        cam.zFar = 150
        cam.wantsHDR = true
        cam.wantsExposureAdaptation = false
        cam.exposureOffset = dusk ? 0.2 : (theme.overcast ? 0.1 : -0.1)
        cam.bloomIntensity = bloom(dusk: dusk)
        cam.bloomThreshold = dusk ? 0.7 : 0.95
        cam.bloomBlurRadius = 12
        cam.screenSpaceAmbientOcclusionIntensity = 1.1
        cam.screenSpaceAmbientOcclusionRadius = 0.3
        cam.vignettingIntensity = theme.overcast ? 0.9 : 0.4
        cam.vignettingPower = 0.6
        cam.saturation = theme.saturation
        cam.contrast = theme.overcast ? 0.12 : 0.05
        let n = SCNNode()
        n.name = cameraName
        n.camera = cam
        n.position = cameraAt
        n.look(at: lookAt)
        return n
    }
}

/// Finds the bundle the textures ship in (the app's, also under unit tests).
final class TextureBundleMarker {}

/// A small seeded generator, so a theme's wear, trees and flowers come out the same every launch.
struct Lcg {
    private var state: UInt64
    init(seed: UInt64) { state = seed &* 0x9E37_79B9_7F4A_7C15 | 1 }
    /// A number in 0..<1.
    mutating func unit() -> Float {
        state = state &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
        return Float(state >> 40) / Float(1 << 24)
    }
}

extension UIColor {
    /// The same hue at `factor` of its brightness.
    func withBrightness(_ factor: CGFloat) -> UIColor {
        var h: CGFloat = 0, s: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        guard getHue(&h, saturation: &s, brightness: &b, alpha: &a) else { return self }
        return UIColor(hue: h, saturation: s, brightness: min(1, b * factor), alpha: a)
    }
}
