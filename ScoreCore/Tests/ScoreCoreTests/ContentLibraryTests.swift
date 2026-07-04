import XCTest
@testable import ScoreCore

final class ContentLibraryTests: XCTestCase {
    func testAllPresetsLoad() throws {
        let presets = try ContentLibrary.loadPresets()
        XCTAssertEqual(presets.map(\.id), ContentLibrary.presetIDs)
    }

    func testTableTennisPresetRules() throws {
        let preset = try ContentLibrary.loadPreset(id: "table_tennis")
        guard case .pointBased(let rules) = preset.scoringSystem else {
            return XCTFail("table tennis must be point-based")
        }
        XCTAssertEqual(rules.pointsToWinGame, 11)
        XCTAssertEqual(rules.mustWinBy, 2)
        XCTAssertEqual(rules.gamesToWinMatch, 3)
        XCTAssertEqual(rules.serveRotation, .everyNPoints(2))
        XCTAssertEqual(rules.switchSidesRule?.decidingGameAtPoints, 5)
    }

    func testTennisPresetRules() throws {
        let preset = try ContentLibrary.loadPreset(id: "tennis")
        guard case .tennisStyle(let rules) = preset.scoringSystem else {
            return XCTFail("tennis must be tennis-style")
        }
        XCTAssertEqual(rules.gamesPerSet, 6)
        XCTAssertEqual(rules.setsToWinMatch, 2)
        XCTAssertEqual(rules.tiebreakAtGamesAll, 6)
        XCTAssertEqual(rules.tiebreakPoints, 7)
        XCTAssertTrue(rules.advantageScoring)
    }

    func testBadmintonPresetHasCap() throws {
        let preset = try ContentLibrary.loadPreset(id: "badminton")
        guard case .pointBased(let rules) = preset.scoringSystem else {
            return XCTFail("badminton must be point-based")
        }
        XCTAssertEqual(rules.pointsToWinGame, 21)
        XCTAssertEqual(rules.maxPointCap, 30)
        XCTAssertEqual(rules.serveRotation, .winnerServes)
    }

    func testVolleyballDecidingSetOverride() throws {
        let preset = try ContentLibrary.loadPreset(id: "volleyball")
        guard case .pointBased(let rules) = preset.scoringSystem else {
            return XCTFail("volleyball must be point-based")
        }
        XCTAssertEqual(rules.pointsToWinGame, 25)
        XCTAssertEqual(rules.decidingGamePointsToWin, 15)
    }

    func testAllSkinsLoad() throws {
        let skins = try ContentLibrary.loadSkins()
        XCTAssertEqual(skins.map(\.id), ContentLibrary.skinIDs)
        XCTAssertNil(skins.first { $0.id == "classic_dark" }?.productID, "Classic Dark is the free skin")
        XCTAssertNotNil(skins.first { $0.id == "stadium_night" }?.productID)
    }

    func testPresetCodableRoundTrip() throws {
        for preset in try ContentLibrary.loadPresets() {
            let data = try JSONEncoder().encode(preset)
            let decoded = try JSONDecoder().decode(SportPreset.self, from: data)
            XCTAssertEqual(decoded, preset)
        }
    }
}
