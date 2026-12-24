import XCTest
@testable import SpogMacCore

final class AppScaleTests: XCTestCase {
    func testScaleFactorsAndTitles() {
        XCTAssertEqual(AppScale.allCases.count, 5)
        XCTAssertEqual(AppScale.small.factor, 0.9, accuracy: 0.0001)
        XCTAssertEqual(AppScale.standard.factor, 1.0, accuracy: 0.0001)
        XCTAssertEqual(AppScale.medium.factor, 1.1, accuracy: 0.0001)
        XCTAssertEqual(AppScale.large.factor, 1.25, accuracy: 0.0001)
        XCTAssertEqual(AppScale.extraLarge.factor, 1.5, accuracy: 0.0001)
        XCTAssertEqual(AppScale.standard.displayTitle, "100%")
        XCTAssertEqual(AppScale.extraLarge.displayTitle, "150%")
    }

    func testLargerAndSmallerClampAtEnds() {
        XCTAssertEqual(AppScale.small.smaller, nil)
        XCTAssertEqual(AppScale.small.larger, .standard)
        XCTAssertEqual(AppScale.standard.larger, .medium)
        XCTAssertEqual(AppScale.standard.smaller, .small)
        XCTAssertEqual(AppScale.medium.larger, .large)
        XCTAssertEqual(AppScale.large.larger, .extraLarge)
        XCTAssertEqual(AppScale.extraLarge.larger, nil)
        XCTAssertEqual(AppScale.extraLarge.smaller, .large)

        // Walking up from the minimum reaches the maximum in order.
        var current = AppScale.small
        var visited: [AppScale] = [current]
        while let next = current.larger {
            current = next
            visited.append(current)
        }
        XCTAssertEqual(visited, AppScale.allCases)
        XCTAssertEqual(current, .extraLarge)
    }

    func testDefaultsPersistenceAndLegacyDecode() throws {
        var settings = AppSettings()
        XCTAssertEqual(settings.appScale, .standard)

        settings.appScale = .large
        let data = try JSONEncoder().encode(settings)
        let decoded = try JSONDecoder().decode(AppSettings.self, from: data)
        XCTAssertEqual(decoded.appScale, .large)

        let legacy = try JSONDecoder().decode(AppSettings.self, from: Data("{}".utf8))
        XCTAssertEqual(legacy.appScale, .standard)

        let unknown = try JSONDecoder().decode(
            AppSettings.self,
            from: Data(#"{"appScale":"giant"}"#.utf8)
        )
        XCTAssertEqual(unknown.appScale, .standard)
    }
}
