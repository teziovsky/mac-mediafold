import Foundation
@testable import Mediafold
import XCTest

@MainActor
final class UpdatesModelTests: XCTestCase {
    private var events: [String] = []

    private func makeModel() -> UpdatesModel {
        UpdatesModel(hooks: .init(
            setChecksAutomatically: { [unowned self] in events.append("automatic \($0)") },
            check: { [unowned self] in events.append("check") }
        ))
    }

    func testABuildWithoutAFeedDoesNotUpdateItself() {
        let model = UpdatesModel(hooks: nil)
        XCTAssertFalse(model.isSupported)
        model.checkNow()
        model.setChecksAutomatically(true)
        XCTAssertFalse(model.checksAutomatically)
    }

    func testAFoundVersionStaysOfferedUntilItIsSkippedOrGone() {
        let model = makeModel()
        model.found("1.1.0")
        XCTAssertEqual(model.availableVersion, "1.1.0")
        model.chose(.later)
        XCTAssertEqual(model.availableVersion, "1.1.0", "Remind Me Later keeps the offer")
        model.chose(.skip)
        XCTAssertNil(model.availableVersion)
        model.found("1.2.0")
        model.upToDate()
        XCTAssertNil(model.availableVersion)
    }

    func testInstallingKeepsTheOfferInCaseItFails() {
        let model = makeModel()
        model.found("1.1.0")
        model.chose(.install)
        XCTAssertEqual(model.availableVersion, "1.1.0")
    }

    func testSwitchAndButtonReachTheUpdater() {
        let model = makeModel()
        model.setChecksAutomatically(true)
        model.checkNow()
        XCTAssertTrue(model.checksAutomatically)
        XCTAssertEqual(events, ["automatic true", "check"])
    }

    func testTheUpdatersOwnStateIsShown() {
        let model = makeModel()
        let date = Date(timeIntervalSince1970: 1_000)
        model.refresh(checksAutomatically: true, lastCheck: date)
        XCTAssertTrue(model.checksAutomatically)
        XCTAssertEqual(model.lastCheck, date)
        XCTAssertTrue(events.isEmpty, "Showing the state does not set it again")
    }

    func testOnlyAReleaseBuildNamesAFeed() {
        XCTAssertFalse(UpdatesModel.hasFeed(["SUFeedURL": ""]))
        XCTAssertFalse(UpdatesModel.hasFeed([:]))
        XCTAssertFalse(UpdatesModel.hasFeed(["SUFeedURL": "https://example.com/appcast.xml", "SUPublicEDKey": ""]))
        XCTAssertTrue(UpdatesModel.hasFeed(["SUFeedURL": "https://example.com/appcast.xml", "SUPublicEDKey": "key"]))
    }

    func testCheckForUpdatesReachesTheUpdater() {
        let state = AppState()
        state.playsAlertSound = false
        state.updates = makeModel()
        state.run(.checkForUpdates)
        XCTAssertEqual(events, ["check"])
        XCTAssertNil(state.notice)
    }

    func testCheckForUpdatesWorksWhileAnotherWindowIsInFront() {
        let state = AppState()
        state.playsAlertSound = false
        state.isPresentingModalUI = { true }
        state.updates = makeModel()
        XCTAssertEqual(state.decision(for: .checkForUpdates), .perform)
    }

    func testACopyBuiltFromSourceExplainsWhyItDoesNotUpdate() {
        let state = AppState()
        state.playsAlertSound = false
        state.isPresentingModalUI = { false }
        XCTAssertEqual(
            state.decision(for: .checkForUpdates),
            .notice("This copy was built from source, so it does not update itself.")
        )
    }
}
