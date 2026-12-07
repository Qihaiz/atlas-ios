import XCTest

/// Real new-account editing only: no authentication bypass or plaintext inspection of a saved secret.
/// Mask equality proves the draft remains nonempty with the same displayed mask, not plaintext equality.
final class AtlasCredentialEditingTests: XCTestCase {
    private let session = UUID().uuidString
    private let syntheticSecret = "Synthetic-Only-Atlas-Secret-42!"
    private var detailTitle: String?

    override func setUpWithError() throws {
        continueAfterFailure = false
        executionTimeAllowance = 180
    }

    @MainActor private func launch() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = [
            "--atlas-ui-test", "--atlas-test-session", session, "--atlas-test-reset",
            "-atlas.onboarded", "YES", "-atlas.requireUnlock", "NO", "-atlas.mask", "NO"
        ]
        app.launch()
        XCTAssertTrue(app.buttons["atlas.add"].firstMatch.waitForExistence(timeout: 15))
        return app
    }

    @MainActor private func relaunch(_ app: XCUIApplication) {
        app.terminate()
        app.launchArguments.removeAll { $0 == "--atlas-test-reset" }
        app.launch()
        XCTAssertTrue(app.buttons["atlas.add"].firstMatch.waitForExistence(timeout: 15))
    }

    @MainActor private func scrollContext(in app: XCUIApplication, search: Bool = false)
        -> (scroll: XCUIElement, window: XCUIElement, navigation: XCUIElement?, bottom: XCUIElement?)? {
        if search {
            return (app.scrollViews.containing(.textField, identifier: "atlas.search.field").firstMatch,
                    app.windows.containing(.textField, identifier: "atlas.search.field").firstMatch,
                    nil, app.tabBars.firstMatch)
        }
        let editor = app.scrollViews["atlas.editor.scroll"].firstMatch
        if editor.exists {
            return (editor, app.windows.containing(.scrollView, identifier: "atlas.editor.scroll").firstMatch,
                    app.navigationBars.containing(.button, identifier: "atlas.editor.save").firstMatch,
                    app.buttons["atlas.editor.saveContinue"].firstMatch)
        }
        guard let detailTitle else {
            XCTFail("The credential scenario has no active editor or named account detail.")
            return nil
        }
        return (app.scrollViews["atlas.account.detailScroll"].firstMatch,
                app.windows.containing(.scrollView, identifier: "atlas.account.detailScroll").firstMatch,
                app.navigationBars[detailTitle].firstMatch, nil)
    }

    @MainActor private func reach(_ element: XCUIElement, in app: XCUIApplication, towardsTop: Bool = false,
                                  requiresHittable: Bool = true) {
        guard let context = scrollContext(in: app) else { return }
        app.atlasReach(element, in: context.scroll, window: context.window, navigationBar: context.navigation,
                       bottomBar: context.bottom, requiresHittable: requiresHittable, towardsTop: towardsTop)
    }

    @MainActor private func focus(_ field: XCUIElement, in app: XCUIApplication, search: Bool = false,
                                  towardsTop: Bool = false) -> Bool {
        guard let context = scrollContext(in: app, search: search) else { return false }
        return app.atlasFocus(field, in: context.scroll, window: context.window, navigationBar: context.navigation,
                              bottomBar: context.bottom, towardsTop: towardsTop)
    }

    @MainActor private func tap(_ element: XCUIElement) {
        XCTAssertTrue(element.waitForExistence(timeout: 10))
        let ready = XCTNSPredicateExpectation(predicate: NSPredicate(format: "hittable == true"), object: element)
        XCTAssertEqual(XCTWaiter.wait(for: [ready], timeout: 8), .completed, "Unreachable control: \(element.identifier)")
        element.tap()
    }

    @MainActor private func fill(_ identifier: String, with value: String, in app: XCUIApplication, towardsTop: Bool = false) {
        let field = app.textFields[identifier].firstMatch
        guard focus(field, in: app, search: identifier == "atlas.search.field", towardsTop: towardsTop) else { return }
        field.atlasReplaceText(with: value)
    }

    @MainActor private func dismissKeyboard(_ app: XCUIApplication) {
        if app.keyboards.firstMatch.exists {
            tap(app.buttons["收起键盘"].firstMatch)
            let gone = XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == false"), object: app.keyboards.firstMatch)
            XCTAssertEqual(XCTWaiter.wait(for: [gone], timeout: 8), .completed)
        }
    }

    @MainActor private func choose(_ option: String, for title: String, in app: XCUIApplication, towardsTop: Bool = false) {
        let row = app.buttons[title].firstMatch
        reach(row, in: app, towardsTop: towardsTop)
        tap(row)
        tap(app.buttons[option].firstMatch)
        XCTAssertEqual(row.value as? String, option)
    }

    @MainActor private func maskedValue(_ app: XCUIApplication) -> String {
        let field = app.secureTextFields["atlas.account.secret"].firstMatch
        reach(field, in: app)
        // A placeholder or an empty field must never be mistaken for a retained password.
        let masked = XCTNSPredicateExpectation(predicate: NSPredicate(format: "value MATCHES %@", "[•●*]+"), object: field)
        XCTAssertEqual(XCTWaiter.wait(for: [masked], timeout: 8), .completed,
                       "The existing draft password must have a nonempty secure mask.")
        let value = field.value as? String ?? ""
        XCTAssertFalse(value.isEmpty)
        XCTAssertNotEqual(value, field.placeholderValue)
        return value
    }

    @MainActor private func beginAccount(_ username: String, in app: XCUIApplication) -> String {
        tap(app.buttons["atlas.add"].firstMatch)
        tap(app.buttons["atlas.new.account"].firstMatch)
        XCTAssertTrue(app.navigationBars["新建账户"].firstMatch.waitForExistence(timeout: 10))
        fill("atlas.account.platformName", with: "Google", in: app)
        fill("atlas.account.username", with: username, in: app)
        dismissKeyboard(app)
        let more = app.buttons["atlas.editor.more"].firstMatch
        reach(more, in: app)
        tap(more)
        let method = app.buttons["登录方式"].firstMatch
        reach(method, in: app)
        XCTAssertEqual(method.value as? String, "密码", "A platform suggestion must not infer a third-party login method.")
        let location = app.buttons["保存位置"].firstMatch
        reach(location, in: app)
        XCTAssertEqual(location.value as? String, "Atlas 加密保险库")
        let field = app.secureTextFields["atlas.account.secret"].firstMatch
        guard focus(field, in: app) else { return "" }
        let initial = field.value as? String ?? ""
        XCTAssertTrue(initial.isEmpty || initial == field.placeholderValue)
        field.typeText(syntheticSecret)
        dismissKeyboard(app)
        return maskedValue(app)
    }

    @MainActor private func save(_ app: XCUIApplication) {
        let save = app.buttons["atlas.editor.save"].firstMatch
        XCTAssertTrue(save.isEnabled)
        tap(save)
        let closed = XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == false"), object: save)
        XCTAssertEqual(XCTWaiter.wait(for: [closed], timeout: 10), .completed)
        XCTAssertTrue(app.buttons["atlas.add"].firstMatch.waitForExistence(timeout: 10))
    }

    @MainActor private func openSavedAccount(_ username: String, in app: XCUIApplication) {
        app.atlasSelectTab("搜索")
        fill("atlas.search.field", with: username, in: app)
        app.textFields["atlas.search.field"].firstMatch.typeText("\n")
        let results = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "atlas.search.accountResult."))
        XCTAssertTrue(results.firstMatch.waitForExistence(timeout: 10))
        XCTAssertEqual(results.count, 1, "Saving the draft must create exactly one account.")
        tap(results.firstMatch)
        XCTAssertTrue(app.navigationBars[username].firstMatch.waitForExistence(timeout: 10))
        detailTitle = username
    }

    @MainActor private func clearPrompt(_ app: XCUIApplication) -> XCUIElement {
        let clear = app.buttons["清除密码"].firstMatch
        reach(clear, in: app)
        tap(clear)
        let popover = app.popovers.firstMatch
        XCTAssertTrue(popover.waitForExistence(timeout: 8))
        XCTAssertTrue(popover.buttons["清除密码"].firstMatch.waitForExistence(timeout: 8))
        XCTAssertTrue(app.staticTexts["保存此表单后生效。切换登录方式不会自动删除密码。"].firstMatch.exists)
        return popover
    }

    @MainActor private func cancelClearPrompt(_ popover: XCUIElement, in app: XCUIApplication) {
        let cancel = popover.buttons["取消"].firstMatch
        if cancel.exists && cancel.isHittable {
            tap(cancel)
        } else {
            // iOS 26 can omit a cancel-role button. Dismiss the actual native popover outside its bounds.
            let dismissRegion = app.otherElements["PopoverDismissRegion"].firstMatch
            XCTAssertTrue(dismissRegion.waitForExistence(timeout: 8))
            XCTAssertTrue(dismissRegion.isHittable)
            let visible = dismissRegion.frame.intersection(app.frame)
            let candidates = [
                CGPoint(x: visible.minX + visible.width * 0.1, y: visible.midY),
                CGPoint(x: visible.maxX - visible.width * 0.1, y: visible.midY),
                CGPoint(x: visible.midX, y: visible.maxY - visible.height * 0.1)
            ]
            guard let point = candidates.first(where: {
                visible.contains($0) && !popover.frame.insetBy(dx: -8, dy: -8).contains($0)
            }) else {
                XCTFail("The clear-password confirmation has no visible native dismissal point.")
                return
            }
            dismissRegion.coordinate(withNormalizedOffset: .zero)
                .withOffset(CGVector(dx: point.x - dismissRegion.frame.minX, dy: point.y - dismissRegion.frame.minY)).tap()
        }
        let gone = XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == false"), object: popover)
        XCTAssertEqual(XCTWaiter.wait(for: [gone], timeout: 8), .completed)
        XCTAssertTrue(app.buttons["atlas.editor.save"].firstMatch.exists)
    }

    @MainActor private func snapshot(_ name: String, app: XCUIApplication) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    @MainActor func testNewCredentialSurvivesPlatformLoginAndVaultChangesAfterRelaunch() {
        let app = launch()
        let username = "credential-retained-42"
        let originalMask = beginAccount(username, in: app)
        fill("atlas.account.platformName", with: "Changed Provider", in: app, towardsTop: true)
        dismissKeyboard(app)
        choose("Apple 登录", for: "登录方式", in: app)
        choose("1Password", for: "保存位置", in: app)
        XCTAssertEqual(maskedValue(app), originalMask, "Changing platform, login method, or storage must not empty the current draft password.")
        save(app)

        relaunch(app)
        openSavedAccount(username, in: app)
        XCTAssertTrue(app.staticTexts["Changed Provider"].firstMatch.exists)
        let reveal = app.buttons["atlas.secret.reveal"].firstMatch
        reach(reveal, in: app)
        XCTAssertTrue(app.staticTexts["Apple 登录"].firstMatch.exists)
        XCTAssertTrue(app.staticTexts["1Password"].firstMatch.exists)
        XCTAssertTrue(app.buttons["atlas.secret.copy"].firstMatch.exists)
        XCTAssertTrue(app.buttons["atlas.secret.copy"].firstMatch.isHittable)
        // These controls exist only for a nonempty saved secret. Do not invoke authentication or reveal it.
        snapshot("atlas-credential-preserved-relaunch", app: app)
    }

    @MainActor func testNewCredentialClearCancellationAndConfirmedSaveAfterRelaunch() {
        let app = launch()
        let username = "credential-cleared-42"
        let originalMask = beginAccount(username, in: app)
        choose("1Password", for: "保存位置", in: app, towardsTop: true)
        XCTAssertEqual(maskedValue(app), originalMask)
        cancelClearPrompt(clearPrompt(app), in: app)
        XCTAssertEqual(maskedValue(app), originalMask, "Cancelling the clear confirmation must preserve the draft password.")

        let confirmation = clearPrompt(app)
        let candidates = confirmation.buttons.matching(NSPredicate(format: "label == %@", "清除密码")).allElementsBoundByIndex
        guard let clear = candidates.last(where: { $0.exists && $0.isHittable }) else {
            XCTFail("The visible clear confirmation has no actionable destructive button.")
            return
        }
        tap(clear)
        let closed = XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == false"), object: confirmation)
        XCTAssertEqual(XCTWaiter.wait(for: [closed], timeout: 8), .completed)
        let removed = XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == false"), object: app.secureTextFields["atlas.account.secret"].firstMatch)
        XCTAssertEqual(XCTWaiter.wait(for: [removed], timeout: 8), .completed,
                       "An external-vault draft must remove the secret field after explicit clearing.")
        XCTAssertFalse(app.buttons["清除密码"].firstMatch.exists)
        save(app)

        relaunch(app)
        openSavedAccount(username, in: app)
        let vault = app.scrollViews["atlas.account.detailScroll"].staticTexts["1Password"].firstMatch
        reach(vault, in: app, requiresHittable: false)
        XCTAssertEqual(vault.label, "1Password")
        XCTAssertFalse(app.buttons["atlas.secret.reveal"].exists)
        XCTAssertFalse(app.buttons["atlas.secret.copy"].exists)
        snapshot("atlas-credential-cleared-relaunch", app: app)
    }
}
