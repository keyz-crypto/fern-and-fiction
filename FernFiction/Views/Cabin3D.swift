import SceneKit
import SwiftUI
import UIKit

// MARK: - Themes

/// How a genre's cabin looks. Each cottage is the same log cabin dressed for its genre: Romance is warm and cared
/// for; Mystery & Thriller is abandoned, overgrown and fogged in. (Prototype: two themes; the rest follow.)
struct CabinTheme {
    enum Windows { case lit, boarded }

    var name: String
    var logTint: UIColor
    var roofTint: UIColor
    /// Extra pitch on one roof side, radians: a sagging roof.
    var roofSag: Float
    /// Random lean on logs and boards, radians: 0 is square and kept.
    var wear: Float
    var windows: Windows
    var doorAjar: Bool
    var flowerBoxes: Bool
    var chimneySmoke: Bool
    var lantern: Bool
    var deadTree: Bool
    var grassTint: UIColor
    /// Overcast by day (a flat grey sun) instead of sunshine.
    var overcast: Bool
    var fogDay: (start: CGFloat, end: CGFloat)
    var fogDusk: (start: CGFloat, end: CGFloat)
    var saturation: CGFloat

    static let romance = CabinTheme(
        name: "Romance", logTint: Scene3DPalette.honeyWood, roofTint: Scene3DPalette.warmShingle, roofSag: 0,
        wear: 0, windows: .lit, doorAjar: false, flowerBoxes: true, chimneySmoke: true, lantern: false,
        deadTree: false, grassTint: Scene3DPalette.liveGrass, overcast: false,
        fogDay: (24, 70), fogDusk: (16, 55), saturation: 1.08)

    static let mystery = CabinTheme(
        name: "Mystery & Thriller", logTint: Scene3DPalette.weatheredWood, roofTint: Scene3DPalette.mossShingle,
        roofSag: 0.07, wear: 0.05, windows: .boarded, doorAjar: true, flowerBoxes: false, chimneySmoke: false,
        lantern: true, deadTree: true, grassTint: Scene3DPalette.deadGrass, overcast: true,
        fogDay: (6, 30), fogDusk: (4, 22), saturation: 0.62)

    static func of(_ genre: Genre) -> CabinTheme {
        switch genre {
        case .mystery, .horror: .mystery
        default: .romance
        }
    }
}

// MARK: - Scene

/// Builds one cabin on its patch of meadow, lit for day or dusk. Sizes are in metres.
@MainActor
enum CabinScene {
    static let cameraName = "camera"
    static let lookAt = SCNVector3(0, 1.5, 0.8)

    // Cabin footprint.
    static let width: Float = 6.0, depth: Float = 4.4
    static let logRadius: Float = 0.16, logRows = 8
    static var rowStep: Float { logRadius * 2 * 0.9 }
    static let footing: Float = 0.45
    static var wallTop: Float { footing + Float(logRows) * rowStep }
    static let pitch: Float = 0.66 // about 38 degrees

    static func make(theme: CabinTheme, dusk: Bool) -> SCNScene {
        var rng = Lcg(seed: theme.overcast ? 13 : 7)
        let scene = SCNScene()
        let root = scene.rootNode

        environment(scene, theme: theme, dusk: dusk)
        root.addChildNode(ground(theme))
        root.addChildNode(cabin(theme: theme, dusk: dusk, &rng))
        trees(root, theme: theme, &rng)
        path(root, &rng)
        lights(root, theme: theme, dusk: dusk)
        root.addChildNode(camera(theme: theme, dusk: dusk))
        return scene
    }

    // MARK: Materials

    static func image(_ name: String) -> UIImage? {
        let bundle = Bundle(for: TextureBundleMarker.self)
        guard let path = bundle.path(forResource: name, ofType: "jpg") else { return nil }
        return UIImage(contentsOfFile: path)
    }

    /// The colour map multiplied by `tint` (white leaves it as photographed). Cached: each set is tinted a few ways.
    private static var tinted: [String: UIImage] = [:]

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

    static func plain(_ color: UIColor, roughness: CGFloat = 0.9, emission: UIColor? = nil,
                      emissionIntensity: CGFloat = 1) -> SCNMaterial {
        let m = SCNMaterial()
        m.lightingModel = .physicallyBased
        m.diffuse.contents = color
        m.roughness.contents = roughness
        m.metalness.contents = 0.0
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

    // MARK: Cabin

    static func cabin(theme: CabinTheme, dusk: Bool, _ rng: inout Lcg) -> SCNNode {
        let cabin = SCNNode()
        let r = logRadius, s = rowStep, w = width, d = depth
        let logs = textured("logs", repeats: (1, 3), tint: theme.logTint, rotate: true)
        let ends = textured("logs", repeats: (0.4, 0.4), tint: theme.logTint)
        let stone = textured("stone", repeats: (4, 0.6))

        // Stone footing.
        cabin.addChildNode(node(SCNBox(width: CGFloat(w + 0.5), height: CGFloat(footing), length: CGFloat(d + 0.5),
                                       chamferRadius: 0.04), stone, at: SCNVector3(0, footing / 2, 0)))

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

        // Walls: front and back logs run along x, side logs along z, half a row apart so the corners interlock.
        for i in 0..<logRows {
            let y = footing + r + Float(i) * s
            log(length: w + 0.8, at: SCNVector3(0, y, d / 2), alongX: true)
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

        // Roof: two shingled slabs meeting at a ridge along x. A sagging roof drops one side a little.
        let overhang: Float = 0.6
        let run = d / 2 + overhang
        let ridgeY = wallTop + (d / 2) * tan(pitch) + 0.08
        let slope = run / cos(pitch)
        let shingles = textured("shingles", repeats: ((w + 1.4) / 1.6, slope / 1.6), tint: theme.roofTint,
                                roughness: 0.92)
        for side: Float in [1, -1] {
            let sag = side > 0 ? theme.roofSag : 0
            let p = pitch + sag
            let slab = SCNBox(width: CGFloat(w + 1.4), height: 0.14, length: CGFloat(slope), chamferRadius: 0.02)
            let n = node(slab, shingles, at: SCNVector3(0, ridgeY - (run / 2) * tan(p) + 0.07, side * run / 2),
                         euler: SCNVector3(side * p, 0, sag * 0.6))
            cabin.addChildNode(n)
        }
        cabin.addChildNode(node(SCNCylinder(radius: 0.11, height: CGFloat(w + 1.5)), logs,
                                at: SCNVector3(0, ridgeY + 0.1, 0), euler: SCNVector3(0, 0, Float.pi / 2)))

        // Chimney through the back slope.
        let chimneyTop = ridgeY + 1.0
        let chimney = node(SCNBox(width: 0.9, height: CGFloat(chimneyTop), length: 0.9, chamferRadius: 0.03),
                           textured("stone", repeats: (1, 3)), at: SCNVector3(w / 2 - 1.1, chimneyTop / 2, -0.8))
        cabin.addChildNode(chimney)
        if theme.chimneySmoke {
            let puff = SCNNode()
            puff.position = SCNVector3(w / 2 - 1.1, chimneyTop + 0.1, -0.8)
            puff.addParticleSystem(smoke(dusk: dusk))
            cabin.addChildNode(puff)
        }

        // Porch deck, posts and steps.
        let front = d / 2 + r
        let deck = textured("logs", repeats: (3, 1), tint: theme.logTint)
        cabin.addChildNode(node(SCNBox(width: CGFloat(w), height: 0.12, length: 1.6, chamferRadius: 0.01), deck,
                                at: SCNVector3(0, footing - 0.04, front + 0.8)))
        for (i, x) in [-w / 2 + 0.25, w / 2 - 0.25].enumerated() {
            let leaning = theme.wear > 0 && i == 1
            let lean: (Float, Float) = leaning ? (0.12, -0.1) : (0, 0)
            cabin.addChildNode(node(SCNCylinder(radius: 0.09, height: 2.2), logs,
                                    at: SCNVector3(x, footing + 1.1, front + 1.45),
                                    euler: SCNVector3(lean.0, 0, lean.1)))
        }
        cabin.addChildNode(node(SCNBox(width: CGFloat(w + 0.3), height: 0.1, length: 1.9, chamferRadius: 0.01),
                                shingles, at: SCNVector3(0, footing + 2.38, front + 0.85),
                                euler: SCNVector3(0.22 + theme.roofSag, 0, 0)))
        for step in 0..<2 {
            cabin.addChildNode(node(SCNBox(width: 1.4, height: 0.16, length: 0.4, chamferRadius: 0.02), stone,
                                    at: SCNVector3(-0.9, 0.08 + Float(step) * 0.16, front + 1.8 - Float(step) * 0.3)))
        }

        // Door: dark planks; ajar onto blackness when abandoned.
        let doorFace = front + 0.02
        cabin.addChildNode(node(SCNBox(width: 1.1, height: 2.05, length: 0.04, chamferRadius: 0),
                                plain(Scene3DPalette.darkInterior), at: SCNVector3(-0.9, footing + 1.03, doorFace)))
        let hinge = SCNNode()
        hinge.position = SCNVector3(-1.42, footing + 1.03, doorFace + 0.05)
        let swing: Float = theme.doorAjar ? -0.55 : 0
        hinge.eulerAngles = SCNVector3(0, swing, 0)
        let door = node(SCNBox(width: 1.0, height: 2.0, length: 0.08, chamferRadius: 0.01),
                        textured("logs", repeats: (0.6, 1.4), tint: theme.logTint.withBrightness(0.6), rotate: true),
                        at: SCNVector3(0.5, 0, 0))
        hinge.addChildNode(door)
        cabin.addChildNode(hinge)

        // Windows either side of the door's wall, and one on the gable end.
        for (x, z, yaw) in [(Float(1.4), doorFace, Float(0)), (w / 2 + r + 0.02, Float(0.2), Float.pi / 2)] {
            cabin.addChildNode(window(theme: theme, dusk: dusk, at: SCNVector3(x, footing + 1.35, z), yaw: yaw, &rng))
        }
        return cabin
    }

    static func window(theme: CabinTheme, dusk: Bool, at p: SCNVector3, yaw: Float, _ rng: inout Lcg) -> SCNNode {
        let n = SCNNode()
        n.position = p
        n.eulerAngles = SCNVector3(0, yaw, 0)
        let frame = textured("logs", repeats: (0.5, 0.5), tint: theme.logTint.withBrightness(0.75))
        n.addChildNode(node(SCNBox(width: 1.15, height: 1.05, length: 0.08, chamferRadius: 0.01), frame,
                            at: SCNVector3(0, 0, 0)))
        let lit = theme.windows == .lit && dusk
        let glass = theme.windows == .boarded ? plain(Scene3DPalette.darkInterior, roughness: 0.4)
            : lit ? plain(Scene3DPalette.lamp, roughness: 0.3, emission: Scene3DPalette.lamp, emissionIntensity: 2.2)
            : plain(Scene3DPalette.glassDay, roughness: 0.08)
        n.addChildNode(node(SCNBox(width: 0.92, height: 0.82, length: 0.03, chamferRadius: 0), glass,
                            at: SCNVector3(0, 0, 0.04)))
        // Muntins.
        n.addChildNode(node(SCNBox(width: 0.05, height: 0.82, length: 0.05, chamferRadius: 0), frame, at: SCNVector3(0, 0, 0.06)))
        n.addChildNode(node(SCNBox(width: 0.92, height: 0.05, length: 0.05, chamferRadius: 0), frame, at: SCNVector3(0, 0, 0.06)))

        switch theme.windows {
        case .boarded:
            let board = textured("logs", repeats: (1.5, 0.3), tint: theme.logTint.withBrightness(0.85))
            for (y, tilt) in [(Float(0.25), Float(0.12)), (Float(-0.05), Float(-0.18)), (Float(-0.3), Float(0.06))] {
                n.addChildNode(node(SCNBox(width: 1.35, height: 0.16, length: 0.04, chamferRadius: 0.005), board,
                                    at: SCNVector3(0, y, 0.1), euler: SCNVector3(0, 0, tilt + (rng.unit() - 0.5) * 0.08)))
            }
        case .lit:
            if theme.flowerBoxes {
                let box = textured("logs", repeats: (1.2, 0.3), tint: theme.logTint.withBrightness(0.7))
                n.addChildNode(node(SCNBox(width: 1.2, height: 0.22, length: 0.3, chamferRadius: 0.02), box,
                                    at: SCNVector3(0, -0.66, 0.18)))
                for i in 0..<16 {
                    let petal = plain(Scene3DPalette.petals[i % Scene3DPalette.petals.count], roughness: 0.7)
                    n.addChildNode(node(SCNSphere(radius: CGFloat(0.06 + 0.03 * rng.unit())), petal,
                                        at: SCNVector3(-0.5 + Float(i) / 15, -0.5 + 0.08 * rng.unit(),
                                                       0.12 + 0.12 * rng.unit())))
                }
            }
        }
        return n
    }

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
            .opacity: SCNParticlePropertyController(animation: {
                let fade = CAKeyframeAnimation()
                fade.values = [0.0, 1.0, 0.0]
                fade.keyTimes = [0, 0.2, 1]
                return fade
            }()),
        ]
        ps.warmupDuration = 4
        return ps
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
        let plane = SCNPlane(width: 90, height: 90)
        let n = node(plane, textured("grass", repeats: (36, 36), tint: theme.grassTint, roughness: 0.95),
                     at: SCNVector3Zero, euler: SCNVector3(-Float.pi / 2, 0, 0))
        n.castsShadow = false
        return n
    }

    static func path(_ root: SCNNode, _ rng: inout Lcg) {
        let stone = textured("stone", repeats: (0.6, 0.6))
        var z: Float = depth / 2 + 2.6
        var x: Float = -0.9
        while z < 12 {
            let flag = SCNCylinder(radius: CGFloat(0.28 + 0.08 * rng.unit()), height: 0.06)
            flag.radialSegmentCount = 9
            root.addChildNode(node(flag, stone, at: SCNVector3(x, 0.02, z),
                                   euler: SCNVector3(0, rng.unit() * 3, 0)))
            z += 0.75 + 0.15 * rng.unit()
            x += (rng.unit() - 0.4) * 0.35
        }
    }

    static func trees(_ root: SCNNode, theme: CabinTheme, _ rng: inout Lcg) {
        let bark = textured("logs", repeats: (1, 2), tint: Scene3DPalette.deadWood, rotate: true)
        let needles = plain(theme.overcast ? Scene3DPalette.pineNeedles.withBrightness(0.7) : Scene3DPalette.pineNeedles,
                            roughness: 0.95)
        let spots: [(Float, Float, Float)] = [(-7, -5, 1.2), (-4.5, -8, 1.5), (-1, -9.5, 1.3), (3, -8.5, 1.6),
                                              (6.5, -6, 1.3), (9, -2, 1.1), (-9, 0, 1.4), (-10, -9, 1.7),
                                              (8.5, -11, 1.8), (12, -6, 1.5)]
        for (x, z, scale) in spots {
            let tree = SCNNode()
            tree.position = SCNVector3(x + rng.unit(), 0, z + rng.unit())
            tree.scale = SCNVector3(scale, scale * (0.9 + 0.3 * rng.unit()), scale)
            tree.addChildNode(node(SCNCylinder(radius: 0.14, height: 1.2), bark, at: SCNVector3(0, 0.6, 0)))
            let tiers: [(CGFloat, CGFloat)] = [(1.3, 2.0), (1.0, 1.7), (0.7, 1.4), (0.4, 1.1)]
            for (i, (radius, height)) in tiers.enumerated() {
                tree.addChildNode(node(SCNCone(topRadius: 0, bottomRadius: radius, height: height), needles,
                                       at: SCNVector3(0, 1.2 + Float(i) * 0.75 + Float(height) / 2 - 0.2, 0)))
            }
            root.addChildNode(tree)
        }
        if theme.deadTree {
            let dead = SCNNode()
            dead.position = SCNVector3(-4.6, 0, 2.2)
            let grey = textured("logs", repeats: (1, 2), tint: Scene3DPalette.deadWood, rotate: true)
            dead.addChildNode(node(SCNCone(topRadius: 0.06, bottomRadius: 0.22, height: 5.2), grey,
                                   at: SCNVector3(0, 2.6, 0), euler: SCNVector3(0.05, 0, 0.08)))
            let branches: [(Float, Float, Float, Float)] = [(2.4, 0.3, 0.9, 1.8), (3.2, 2.4, 0.8, 1.5),
                                                           (3.9, 4.1, 1.0, 1.2), (4.4, 1.2, 0.7, 0.9)]
            for (y, yaw, tilt, length) in branches {
                let branch = SCNNode()
                branch.position = SCNVector3(0, y, 0)
                branch.eulerAngles = SCNVector3(0, yaw, tilt)
                branch.addChildNode(node(SCNCone(topRadius: 0.02, bottomRadius: 0.07, height: CGFloat(length)), grey,
                                         at: SCNVector3(0, length / 2, 0)))
                dead.addChildNode(branch)
            }
            root.addChildNode(dead)
        }
        // A few boulders.
        let rock = textured("stone", repeats: (1, 1))
        let boulders: [(Float, Float, Float)] = [(4.8, 3.4, 0.55), (-3.2, 5.6, 0.4), (5.6, -1.6, 0.7)]
        for (x, z, size) in boulders {
            let boulder = node(SCNSphere(radius: CGFloat(size)), rock, at: SCNVector3(x, size * 0.35, z))
            boulder.scale = SCNVector3(1.3, 0.7, 1)
            root.addChildNode(boulder)
        }
    }

    // MARK: Light, sky and camera

    static func environment(_ scene: SCNScene, theme: CabinTheme, dusk: Bool) {
        let top = dusk ? Scene3DPalette.skyDusk : Scene3DPalette.skyDay
        var horizon = dusk ? Scene3DPalette.horizonDusk : Scene3DPalette.horizonDay
        if theme.overcast { horizon = dusk ? Scene3DPalette.fogMysteryDusk : Scene3DPalette.fogMystery }
        let sky = skyImage(top: theme.overcast ? horizon.withBrightness(0.85) : top, horizon: horizon,
                           ground: theme.grassTint.withBrightness(dusk ? 0.2 : 0.45))
        scene.background.contents = sky
        scene.lightingEnvironment.contents = sky
        scene.lightingEnvironment.intensity = dusk ? 0.35 : (theme.overcast ? 0.9 : 1.2)
        let fog = dusk ? theme.fogDusk : theme.fogDay
        scene.fogStartDistance = fog.start
        scene.fogEndDistance = fog.end
        scene.fogDensityExponent = 1.4
        scene.fogColor = horizon
    }

    /// An equirectangular sky: `top` overhead fading to `horizon`, then `ground` below.
    static func skyImage(top: UIColor, horizon: UIColor, ground: UIColor) -> UIImage {
        UIGraphicsImageRenderer(size: CGSize(width: 512, height: 256)).image { ctx in
            let colors = [top.cgColor, horizon.cgColor, horizon.cgColor, ground.cgColor] as CFArray
            let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors,
                                      locations: [0, 0.47, 0.5, 0.56])!
            ctx.cgContext.drawLinearGradient(gradient, start: .zero, end: CGPoint(x: 0, y: 256), options: [])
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
        sun.color = dusk ? Scene3DPalette.sunDusk : (theme.overcast ? Scene3DPalette.sunOvercast : Scene3DPalette.sunDay)
        sun.intensity = dusk ? (theme.overcast ? 180 : 420) : (theme.overcast ? 650 : 1400)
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

        if dusk && theme.windows == .lit {
            let lamp = SCNLight()
            lamp.type = .omni
            lamp.color = Scene3DPalette.lamp
            lamp.intensity = 900
            lamp.attenuationStartDistance = 0.5
            lamp.attenuationEndDistance = 6
            let lampNode = SCNNode()
            lampNode.light = lamp
            lampNode.position = SCNVector3(1.4, footing + 1.3, depth / 2 + 0.9)
            root.addChildNode(lampNode)
        }
        if theme.lantern {
            let lantern = SCNNode(geometry: {
                let box = SCNBox(width: 0.16, height: 0.24, length: 0.16, chamferRadius: 0.02)
                box.materials = [plain(Scene3DPalette.lantern, roughness: 0.4, emission: Scene3DPalette.lantern,
                                       emissionIntensity: dusk ? 1.6 : 0.3)]
                return box
            }())
            lantern.position = SCNVector3(-0.1, footing + 2.05, depth / 2 + logRadius + 0.25)
            let glow = SCNLight()
            glow.type = .omni
            glow.color = Scene3DPalette.lantern
            glow.intensity = dusk ? 260 : 40
            glow.attenuationStartDistance = 0.2
            glow.attenuationEndDistance = 3.5
            lantern.light = glow
            // A slow, uneven flicker.
            let flicker = CAKeyframeAnimation(keyPath: "intensity")
            let base: CGFloat = dusk ? 260 : 40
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
        cam.fieldOfView = 58
        cam.zNear = 0.1
        cam.zFar = 150
        cam.wantsHDR = true
        cam.wantsExposureAdaptation = false
        cam.exposureOffset = dusk ? 0.2 : (theme.overcast ? 0.1 : -0.1)
        cam.bloomIntensity = dusk ? 1.1 : 0.15
        cam.bloomThreshold = dusk ? 0.55 : 0.95
        cam.bloomBlurRadius = 14
        cam.screenSpaceAmbientOcclusionIntensity = 1.1
        cam.screenSpaceAmbientOcclusionRadius = 0.3
        cam.vignettingIntensity = theme.overcast ? 0.9 : 0.4
        cam.vignettingPower = 0.6
        cam.saturation = theme.saturation
        cam.contrast = theme.overcast ? 0.12 : 0.05
        let n = SCNNode()
        n.name = cameraName
        n.camera = cam
        n.position = SCNVector3(7.2, 4.2, 11.5)
        n.look(at: lookAt)
        return n
    }
}

/// Finds the bundle the textures ship in (the app's, also under unit tests).
final class TextureBundleMarker {}

/// A small seeded generator, so a theme's wear and flowers come out the same every launch.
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

// MARK: - View

/// The 3D prototype screen: one genre's cabin, orbitable with a finger. Launch with `-screen cabin3d -cabin mystery`.
struct CabinPrototypeView: View {
    let genre: Genre
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let theme = CabinTheme.of(genre)
        ZStack(alignment: .top) {
            CabinSceneView(theme: theme, dusk: scheme == .dark)
                .ignoresSafeArea()
                .accessibilityLabel("\(genre.name) cabin, 3D")
            HStack(spacing: 10) {
                BlazeView(blaze: genre.blaze, size: 24, plated: false)
                Text(genre.trailName)
                    .font(.poster(22, relativeTo: .headline))
                    .foregroundStyle(Theme.charcoal)
            }
            .padding(.horizontal, 14)
            .frame(minHeight: 44)
            .modifier(SignPlate())
            .padding(.top, 12)
        }
    }
}

struct CabinSceneView: UIViewRepresentable {
    let theme: CabinTheme
    let dusk: Bool

    final class Coordinator { var built = "" }

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> SCNView {
        let view = SCNView()
        view.antialiasingMode = .multisampling4X
        view.backgroundColor = .black
        view.allowsCameraControl = true
        view.rendersContinuously = true
        updateUIView(view, context: context)
        return view
    }

    /// Rebuilds the scene only when the theme or the time of day changes.
    func updateUIView(_ view: SCNView, context: Context) {
        let key = "\(theme.name)-\(dusk)"
        guard context.coordinator.built != key else { return }
        context.coordinator.built = key
        let scene = CabinScene.make(theme: theme, dusk: dusk)
        view.scene = scene
        view.pointOfView = scene.rootNode.childNode(withName: CabinScene.cameraName, recursively: false)
        view.defaultCameraController.target = CabinScene.lookAt
        view.isPlaying = true
    }
}
