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

    func testBothCabinsBuildForDayAndDusk() {
        for theme in [CabinTheme.romance, .mystery] {
            for dusk in [false, true] {
                let scene = CabinScene.make(theme: theme, dusk: dusk)
                XCTAssertNotNil(scene.rootNode.childNode(withName: CabinScene.cameraName, recursively: false)?.camera,
                                "\(theme.name) dusk=\(dusk) has no camera")
                XCTAssertGreaterThan(scene.rootNode.childNodes.count, 5)
            }
        }
    }

    func testGenresPickTheirCabin() {
        XCTAssertEqual(CabinTheme.of(.mystery).name, "Mystery & Thriller")
        XCTAssertEqual(CabinTheme.of(.horror).name, "Mystery & Thriller")
        XCTAssertEqual(CabinTheme.of(.romance).name, "Romance")
    }
}
