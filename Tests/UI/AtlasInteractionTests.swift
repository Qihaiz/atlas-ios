import XCTest

final class AtlasInteractionTests: XCTestCase {
    @MainActor func testCoreTabsAndAddCancel() {
        let app = XCUIApplication()
        app.launchArguments += ["--atlas-ui-test", "-atlas.onboarded", "YES", "-atlas.requireUnlock", "NO", "-atlas.mask", "NO"]
        app.launch()
        let add = app.buttons["atlas.add"]
        XCTAssertTrue(add.waitForExistence(timeout: 15))
        add.tap()
        let email = app.descendants(matching: .any)["atlas.new.email"].firstMatch
        XCTAssertTrue(email.waitForExistence(timeout: 8))
        email.tap()
        let field = app.textFields["name@example.com"]
        XCTAssertTrue(field.waitForExistence(timeout: 8))
        XCTAssertFalse(app.buttons["保存"].isEnabled)
        field.tap()
        field.typeText("first@example.com")
        let save = app.buttons["保存"]
        XCTAssertTrue(save.isEnabled)
        save.tap()
        let next = app.buttons["继续添加"]
        XCTAssertTrue(next.waitForExistence(timeout: 8))
        next.tap()
        XCTAssertTrue(field.waitForExistence(timeout: 8))
        field.tap()
        field.typeText("second@example.com")
        save.tap()
        let done = app.buttons["完成"]
        XCTAssertTrue(done.waitForExistence(timeout: 8))
        done.tap()
        let tab = app.tabBars.buttons["搜索"]
        XCTAssertTrue(tab.waitForExistence(timeout: 8))
        tab.tap()
        let search = app.textFields["atlas.search.field"]
        XCTAssertTrue(search.waitForExistence(timeout: 8))
        search.tap()
        search.typeText("example.com")
        XCTAssertTrue(app.staticTexts.containing(NSPredicate(format: "label CONTAINS %@", "first@example.com")).firstMatch.waitForExistence(timeout: 8))
        XCTAssertTrue(app.staticTexts.containing(NSPredicate(format: "label CONTAINS %@", "second@example.com")).firstMatch.waitForExistence(timeout: 8))
        app.tabBars.buttons["实体"].tap()
        XCTAssertTrue(app.tabBars.buttons["关系"].waitForExistence(timeout: 8))
        app.tabBars.buttons["关系"].tap()
        XCTAssertTrue(app.tabBars.buttons["卡包"].waitForExistence(timeout: 8))
    }
}
