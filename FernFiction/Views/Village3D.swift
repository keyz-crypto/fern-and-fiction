import SceneKit
import SpriteKit
import SwiftUI

/// Wander: the village in 3D, one genre's cabin at a time. Swipe (or the arrows, or the trail strip) to walk the
/// trail to the next cabin; tap the cabin, its sign or "Go in" and the camera walks up to the door, the door
/// swings open onto a lit room, and the cottage screen opens.
///
/// Reduce Motion: cabins cross-fade instead of sliding, and "Go in" opens the cottage at once.
/// VoiceOver: the scene is one element, "Romance cottage, 2 books", which opens on double-tap and walks to the
/// next or previous cottage on swipe up or down.
struct Village3DView: View {
    let catalog: Catalog
    let open: (Genre) -> Void

    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var index: Int
    /// +1 when walking on to the next cabin, −1 when walking back: which way the scene slides.
    @State private var direction = 1
    @State private var entering = false
    /// Bumped each time the village reappears, so the camera is back on the trail and the door is shut.
    @State private var homeToken = 0

    /// Screenshot hook: `-screen village-door` walks up to the door at launch without opening the cottage.
    private let doorShot = UserDefaults.standard.string(forKey: "screen") == "village-door"

    init(catalog: Catalog, here: Genre?, open: @escaping (Genre) -> Void) {
        self.catalog = catalog
        self.open = open
        _index = State(initialValue: here.flatMap { Genre.allCases.firstIndex(of: $0) } ?? 0)
    }

    private var genre: Genre { Genre.allCases[index] }
    private var count: Int { catalog.books(in: genre).count }
    private var countText: String { count == 1 ? "1 book" : "\(count) books" }

    var body: some View {
        ZStack(alignment: .bottom) {
            VillageSceneView(genre: genre, dusk: scheme == .dark, direction: direction, reduceMotion: reduceMotion,
                             entering: entering, homeToken: homeToken, onTapCabin: enter, onSwipe: walk)
                .ignoresSafeArea(edges: .top)
                .accessibilityElement()
                .accessibilityLabel("\(genre.name) cottage, \(countText)")
                .accessibilityHint("Double-tap to go in. Swipe up or down to walk to another cottage.")
                .accessibilityAddTraits(.isButton)
                .accessibilityAction { enter() }
                .accessibilityAdjustableAction { change in
                    switch change {
                    case .increment: walk(1)
                    case .decrement: walk(-1)
                    @unknown default: break
                    }
                }
            controls
        }
        .overlay(alignment: .top) {
            if catalog.isSample {
                Text("Sample shelf while the catalog is built")
                    .font(.reading(.caption1, weight: 500))
                    .foregroundStyle(Theme.charcoal)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .modifier(SignPlate())
                    .dynamicTypeSize(...DynamicTypeSize.accessibility1)
                    .padding(.top, 8)
            }
        }
        .sensoryFeedback(.selection, trigger: index)
        .onAppear {
            entering = false
            homeToken += 1
            if doorShot { DispatchQueue.main.asyncAfter(deadline: .now() + 2) { entering = true } }
        }
    }

    private var controls: some View {
        VStack(spacing: 8) {
            HStack {
                arrow(-1, symbol: "chevron.left")
                Spacer()
                Button(action: enter) {
                    // The count goes under "Go in" when large text leaves no room beside it.
                    ViewThatFits(in: .horizontal) {
                        HStack(alignment: .firstTextBaseline, spacing: 10) {
                            Text("Go in").font(.poster(24, relativeTo: .headline)).lineLimit(1).fixedSize()
                            Text(countText).font(.reading(.subheadline)).lineLimit(1).fixedSize()
                        }
                        VStack(spacing: 0) {
                            Text("Go in").font(.poster(24, relativeTo: .headline)).lineLimit(1).fixedSize()
                            Text(countText).font(.reading(.subheadline)).lineLimit(1).minimumScaleFactor(0.7)
                        }
                    }
                    .foregroundStyle(Theme.charcoal)
                    .padding(.horizontal, 18)
                    .frame(minHeight: 44)
                    .modifier(SignPlate())
                }
                .buttonStyle(MarkerPress())
                .accessibilityLabel("Go in to the \(genre.name) cottage, \(countText)")
                Spacer()
                arrow(1, symbol: "chevron.right")
            }
            trailStrip
        }
        .padding(.horizontal, 16)
        .padding(.bottom, 10)
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .disabled(entering)
    }

    /// The eight trail blazes in walking order; the one you're at is underlined in marigold.
    private var trailStrip: some View {
        // Each blaze is a 44 pt tall target, 40 to 44 pt wide: eight fit across the smallest iPhone.
        HStack(spacing: 0) {
            ForEach(Array(Genre.allCases.enumerated()), id: \.element) { i, g in
                Button { walk(to: i) } label: {
                    BlazeView(blaze: g.blaze, size: 22, plated: false)
                        .frame(minWidth: 40, maxWidth: 44, minHeight: 44)
                        .overlay(alignment: .bottom) {
                            if i == index {
                                Capsule().fill(Theme.marigold).frame(width: 22, height: 4).padding(.bottom, 2)
                            }
                        }
                        .contentShape(Rectangle())
                }
                .accessibilityLabel("\(g.name) cottage")
                .accessibilityAddTraits(i == index ? .isSelected : [])
            }
        }
        .padding(.horizontal, 4)
        .modifier(SignPlate())
    }

    private func arrow(_ by: Int, symbol: String) -> some View {
        let next = Genre.allCases[(index + by + Genre.allCases.count) % Genre.allCases.count]
        return Button { walk(by) } label: {
            Image(systemName: symbol)
                .font(.poster(20, relativeTo: .headline))
                .foregroundStyle(Theme.charcoal)
                .frame(width: 44, height: 44)
                .modifier(SignPlate())
        }
        .buttonStyle(MarkerPress())
        .accessibilityLabel(by < 0 ? "Previous cottage: \(next.name)" : "Next cottage: \(next.name)")
    }

    private func walk(_ by: Int) {
        walk(to: (index + by + Genre.allCases.count) % Genre.allCases.count, direction: by)
    }

    private func walk(to i: Int, direction: Int? = nil) {
        guard !entering, i != index else { return }
        self.direction = direction ?? (i > index ? 1 : -1)
        index = i
    }

    /// Walk up to the door, let it swing open, then open the cottage. Under Reduce Motion, open it at once.
    private func enter() {
        guard !entering else { return }
        guard !reduceMotion else { open(genre); return }
        entering = true
        let target = genre
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.15) { open(target) }
    }
}

/// The SceneKit view behind Wander. Keeps one scene per cabin and time of day, so walking back is instant.
struct VillageSceneView: UIViewRepresentable {
    let genre: Genre
    let dusk: Bool
    let direction: Int
    let reduceMotion: Bool
    let entering: Bool
    let homeToken: Int
    let onTapCabin: () -> Void
    let onSwipe: (Int) -> Void

    @MainActor
    final class Coordinator: NSObject {
        var shown = ""
        var home = -1
        var wasEntering = false
        var scenes: [String: SCNScene] = [:]
        var onTapCabin: () -> Void = {}
        var onSwipe: (Int) -> Void = { _ in }
        weak var view: SCNView?

        func scene(_ genre: Genre, dusk: Bool) -> SCNScene {
            let key = "\(genre.rawValue)-\(dusk)"
            if let hit = scenes[key] { return hit }
            let made = CabinScene.make(theme: CabinTheme.of(genre), dusk: dusk)
            scenes[key] = made
            return made
        }

        @objc func tapped(_ gesture: UITapGestureRecognizer) {
            guard let view else { return }
            let hits = view.hitTest(gesture.location(in: view), options: nil)
            for hit in hits.prefix(3) {
                var node: SCNNode? = hit.node
                while let n = node {
                    if let name = n.name, CabinScene.tappable.contains(name) { onTapCabin(); return }
                    node = n.parent
                }
            }
        }

        @objc func swiped(_ gesture: UISwipeGestureRecognizer) {
            onSwipe(gesture.direction == .left ? 1 : -1)
        }
    }

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> SCNView {
        let view = SCNView()
        view.antialiasingMode = .multisampling4X
        view.backgroundColor = .black
        view.allowsCameraControl = false
        view.rendersContinuously = true
        view.preferredFramesPerSecond = 60
        context.coordinator.view = view
        view.addGestureRecognizer(UITapGestureRecognizer(target: context.coordinator,
                                                         action: #selector(Coordinator.tapped(_:))))
        for direction: UISwipeGestureRecognizer.Direction in [.left, .right] {
            let swipe = UISwipeGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.swiped(_:)))
            swipe.direction = direction
            view.addGestureRecognizer(swipe)
        }
        updateUIView(view, context: context)
        return view
    }

    func updateUIView(_ view: SCNView, context: Context) {
        let c = context.coordinator
        c.onTapCabin = onTapCabin
        c.onSwipe = onSwipe
        let theme = CabinTheme.of(genre)
        let key = "\(genre.rawValue)-\(dusk)"

        if key != c.shown {
            let scene = c.scene(genre, dusk: dusk)
            Self.reset(scene, theme: theme, dusk: dusk)
            let sameCabin = c.shown.hasPrefix("\(genre.rawValue)-")
            if c.shown.isEmpty {
                view.scene = scene
                view.pointOfView = Self.camera(scene)
            } else {
                let transition: SKTransition = reduceMotion || sameCabin
                    ? .fade(withDuration: 0.35)
                    : .push(with: direction > 0 ? .left : .right, duration: 0.6)
                if !reduceMotion && !sameCabin { Self.arrive(scene, from: direction) }
                view.present(scene, with: transition, incomingPointOfView: Self.camera(scene), completionHandler: nil)
            }
            view.isPlaying = true
            c.shown = key
            // Build the neighbours while the reader looks, so the next walk doesn't stall.
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(800))
                let all = Genre.allCases
                guard let i = all.firstIndex(of: genre) else { return }
                for step in [1, -1] { _ = c.scene(all[(i + step + all.count) % all.count], dusk: dusk) }
            }
        }
        if homeToken != c.home {
            if c.home >= 0, let scene = view.scene { Self.reset(scene, theme: theme, dusk: dusk) }
            c.home = homeToken
        }
        if entering && !c.wasEntering, let scene = view.scene { Self.walkToDoor(scene, theme: theme, dusk: dusk) }
        c.wasEntering = entering
    }

    static func camera(_ scene: SCNScene) -> SCNNode? {
        scene.rootNode.childNode(withName: CabinScene.cameraName, recursively: false)
    }

    /// Camera back on the trail at its usual lens, door as the cabin keeps it, the room light as it was.
    static func reset(_ scene: SCNScene, theme: CabinTheme, dusk: Bool) {
        if let cam = camera(scene) {
            cam.removeAllActions()
            cam.position = CabinScene.cameraAt
            cam.look(at: CabinScene.lookAt)
            cam.camera?.fieldOfView = CabinScene.fieldOfView
            if let lens = cam.camera { lens.bloomIntensity = CabinScene.bloom(dusk: dusk) }
        }
        if let door = scene.rootNode.childNode(withName: CabinScene.doorName, recursively: true) {
            door.removeAllActions()
            door.eulerAngles = SCNVector3(0, theme.doorAjar ? -0.55 : 0, 0)
        }
        scene.rootNode.childNode(withName: CabinScene.roomLightName, recursively: true)?.light?.intensity =
            CabinScene.roomBaseline(theme, dusk: dusk)
    }

    /// The camera comes in from the side it walked from and settles on the cabin, as if arriving along the trail.
    static func arrive(_ scene: SCNScene, from direction: Int) {
        guard let cam = camera(scene) else { return }
        let home = CabinScene.cameraAt
        cam.position = SCNVector3(home.x + Float(direction) * 4.5, home.y + 0.6, home.z + 2.5)
        cam.look(at: CabinScene.lookAt)
        let settle = SCNNode()
        settle.position = home
        settle.look(at: CabinScene.lookAt)
        SCNTransaction.begin()
        SCNTransaction.animationDuration = 1.1
        SCNTransaction.animationTimingFunction = CAMediaTimingFunction(controlPoints: 0.16, 1, 0.3, 1)
        cam.position = home
        cam.orientation = settle.orientation
        SCNTransaction.commit()
    }

    /// Up the path to stand on the step before the door, the lens narrowing as you near it; the door swings open and
    /// the room behind it lights up (warm in kept cabins, red at Horror, dark at Mystery).
    static func walkToDoor(_ scene: SCNScene, theme: CabinTheme, dusk: Bool) {
        guard let cam = camera(scene) else { return }
        let front = CabinScene.faces(theme).front
        let into = SCNVector3(CabinScene.doorX, CabinScene.footing + 1.15, front - 1.2)
        let stand = SCNNode()
        stand.position = SCNVector3(CabinScene.doorX + 0.45, CabinScene.footing + 1.6, front + 4.3)
        stand.look(at: into)
        SCNTransaction.begin()
        SCNTransaction.animationDuration = 1.0
        SCNTransaction.animationTimingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        cam.position = stand.position
        cam.orientation = stand.orientation
        cam.camera?.fieldOfView = 40
        // Up close the doorway fills the frame, so the dusk glow is eased off to keep the wood and spines legible.
        cam.camera?.bloomIntensity = CabinScene.bloom(dusk: dusk) * 0.4
        SCNTransaction.commit()

        scene.rootNode.childNode(withName: CabinScene.doorName, recursively: true)?.runAction(.sequence([
            .wait(duration: 0.45),
            .rotateTo(x: 0, y: -1.45, z: 0, duration: 0.5, usesShortestUnitArc: true),
        ]))
        if let light = scene.rootNode.childNode(withName: CabinScene.roomLightName, recursively: true)?.light {
            let target = CabinScene.roomEntered(theme, dusk: dusk)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                SCNTransaction.begin()
                SCNTransaction.animationDuration = 0.5
                light.intensity = target
                SCNTransaction.commit()
            }
        }
    }
}
