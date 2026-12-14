import SceneKit
import XCTest
@testable import FernFiction

@MainActor
final class CabinSceneTests: XCTestCase {
    /// Every texture map the cabins use ships in the app (a missing one silently renders as a flat colour).
    func testTexturesShipInTheApp() {
        let maps = ["logs-color", "logs-normal", "logs-roughness", "shingles-color", "shingles-normal",
                    "stone-color", "stone-normal", "stone-roughness", "grass-color", "grass-normal", "grass-roughness"]
        for name in maps {
            XCTAssertNotNil(CabinScene.image(name), "\(name).jpg is missing from the app bundle")
        }
    }

    func testEveryGenreCabinBuildsForDayAndDusk() {
        for genre in Genre.allCases {
            for dusk in [false, true] {
                let scene = CabinScene.make(theme: CabinTheme.of(genre), dusk: dusk)
                XCTAssertNotNil(scene.rootNode.childNode(withName: CabinScene.cameraName, recursively: false)?.camera,
                                "\(genre) dusk=\(dusk) has no camera")
                XCTAssertGreaterThan(scene.rootNode.childNodes.count, 5)
            }
        }
    }

    /// The village finds the cabin, its sign and its door by name: taps open the cottage, the door swings on entry.
    func testVillageCanFindWhatItTapsAndOpens() {
        for genre in Genre.allCases {
            let root = CabinScene.make(theme: CabinTheme.of(genre), dusk: false).rootNode
            for name in ["cabin", "signpost", CabinScene.doorName, CabinScene.roomLightName] {
                XCTAssertNotNil(root.childNode(withName: name, recursively: true), "\(genre) has no \(name)")
            }
        }
    }

    /// Coming back from a cottage puts the camera back on the trail and the door as the cabin keeps it.
    func testResetReturnsToTheTrail() {
        let theme = CabinTheme.of(.romance)
        let scene = CabinScene.make(theme: theme, dusk: false)
        let camera = VillageSceneView.camera(scene)!
        let door = scene.rootNode.childNode(withName: CabinScene.doorName, recursively: true)!
        camera.position = SCNVector3(0, 9, 0)
        camera.camera?.fieldOfView = 40
        door.eulerAngles = SCNVector3(0, -1.35, 0)
        VillageSceneView.reset(scene, theme: theme, dusk: false)
        XCTAssertEqual(camera.position.x, CabinScene.cameraAt.x, accuracy: 0.001)
        XCTAssertEqual(camera.position.z, CabinScene.cameraAt.z, accuracy: 0.001)
        XCTAssertEqual(door.eulerAngles.y, 0, accuracy: 0.001)
        XCTAssertEqual(camera.camera?.fieldOfView, CabinScene.fieldOfView)
    }

    /// The room light touches only the room, and is off by day until someone walks in.
    func testRoomLightStaysInTheRoom() {
        for genre in Genre.allCases {
            let theme = CabinTheme.of(genre)
            let root = CabinScene.make(theme: theme, dusk: false).rootNode
            let light = root.childNode(withName: CabinScene.roomLightName, recursively: true)!.light!
            XCTAssertEqual(light.categoryBitMask, CabinScene.roomCategory)
            XCTAssertEqual(light.intensity, 0, "\(genre): room lit by day before entering")
        }
    }

    /// Each genre gets its own cabin, named after it.
    func testEachGenreHasItsOwnCabin() {
        for genre in Genre.allCases {
            XCTAssertEqual(CabinTheme.of(genre).name, genre.name)
        }
        XCTAssertEqual(Set(Genre.allCases.map { CabinTheme.of($0).seed }).count, Genre.allCases.count)
    }
}
