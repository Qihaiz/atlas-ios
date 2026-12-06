import XCTest

/// Real interface operations against the isolated DEBUG UI-test vault.
/// The fault is injected at the first live disk write, never by bypassing the editor.
final class AtlasFailureInteractionTests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
        executionTimeAllowance = 180
    }

    @MainActor private func tap(_ element: XCUIElement) {
        XCTAssertTrue(element.waitForExistence(timeout: 10), "Missing control: \(element.identifier)")
        let reachable = XCTNSPredicateExpectation(predicate: NSPredicate(format: "hittable == true"), object: element)
        XCTAssertEqual(XCTWaiter.wait(for: [reachable], timeout: 6), .completed, "Unreachable control: \(element.identifier)")
        element.tap()
    }

    @MainActor private func snapshot(_ name: String, app: XCUIApplication) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    @MainActor func testFirstSaveFailurePreservesDraftAndRetryPersistsAfterRelaunch() {
        let app = XCUIApplication()
        let session = UUID().uuidString
        let name = "Storage Retry Draft"
        let failureMessage = "合成测试：模拟存储写入失败，请重试"
        app.launchArguments = [
            "--atlas-ui-test", "--atlas-test-session", session,
            "--atlas-test-reset", "--atlas-test-fail-first-save",
            "-atlas.onboarded", "YES", "-atlas.requireUnlock", "NO", "-atlas.mask", "NO"
        ]
        app.launch()

        tap(app.buttons["atlas.add"].firstMatch)
        tap(app.buttons["atlas.new.note"].firstMatch)
        let field = app.textFields["atlas.asset.name"].firstMatch
        tap(field)
        field.typeText(name)
        let save = app.buttons["atlas.editor.save"].firstMatch
        XCTAssertTrue(save.isEnabled)
        tap(save)

        let alert = app.alerts["操作未完成"]
        XCTAssertTrue(alert.waitForExistence(timeout: 10), "A failed disk commit must display an actionable error.")
        XCTAssertTrue(alert.staticTexts.containing(NSPredicate(format: "label CONTAINS %@", failureMessage)).firstMatch.exists)
        XCTAssertFalse(app.staticTexts["已保存，可以继续记录"].exists, "A failed write must not show save success.")
        snapshot("atlas-save-failure-visible", app: app)
        tap(alert.buttons["知道了"])

        XCTAssertTrue(save.waitForExistence(timeout: 8), "The editor must remain open after the failed save.")
        XCTAssertTrue(field.waitForExistence(timeout: 8))
        XCTAssertEqual(field.value as? String, name, "The original draft must survive the error.")
        XCTAssertTrue(save.isEnabled)
        XCTAssertFalse(app.staticTexts["已保存，可以继续记录"].exists)
        snapshot("atlas-save-failure-draft-preserved", app: app)

        // The same visible save control retries the unchanged draft. No direct Store calls.
        tap(save)
        let closed = XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == false"), object: save)
        XCTAssertEqual(XCTWaiter.wait(for: [closed], timeout: 10), .completed)
        XCTAssertFalse(alert.exists)
        XCTAssertTrue(app.buttons["atlas.add"].firstMatch.waitForExistence(timeout: 10))

        app.terminate()
        app.launchArguments.removeAll { $0 == "--atlas-test-reset" || $0 == "--atlas-test-fail-first-save" }
        app.launch()
        XCTAssertTrue(app.buttons["atlas.add"].firstMatch.waitForExistence(timeout: 15))
        tap(app.tabBars.buttons["搜索"])
        let search = app.textFields["atlas.search.field"]
        tap(search)
        search.typeText(name + "\n")
        let results = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "atlas.search.assetResult."))
        XCTAssertTrue(results.firstMatch.waitForExistence(timeout: 10))
        XCTAssertEqual(results.count, 1, "Retry must persist exactly one record, without a phantom successful first save.")
        tap(results.firstMatch)
        XCTAssertTrue(app.navigationBars[name].waitForExistence(timeout: 10))
        snapshot("atlas-save-retry-relaunch-detail", app: app)
    }
}
