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

    /// Each genre gets its own cabin, named after it.
    func testEachGenreHasItsOwnCabin() {
        for genre in Genre.allCases {
            XCTAssertEqual(CabinTheme.of(genre).name, genre.name)
        }
        XCTAssertEqual(Set(Genre.allCases.map { CabinTheme.of($0).seed }).count, Genre.allCases.count)
    }
}
