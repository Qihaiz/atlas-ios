import XCTest

/// Real new-account editing only: no authentication bypass or plaintext inspection of a saved secret.
/// Mask equality proves the draft remains nonempty with the same displayed mask, not plaintext equality.
final class AtlasCredentialEditingTests: XCTestCase {
    private let session = UUID().uuidString
    private let syntheticSecret = "Synthetic-Only-Atlas-Secret-42!"
    // There is no password offer before typing a secret or after a fresh relaunch.
    private var mayOfferPasswordSave = false
    private var detailTitle: String?

    /// Evaluate immediately, then wait in read-only intervals within the original deadline.
    /// Native prompt actions happen between intervals, never inside an NSPredicate.
    @MainActor private func waitForCondition(_ predicate: NSPredicate, on element: XCUIElement,
                                             in app: XCUIApplication, timeout: TimeInterval) -> XCTWaiter.Result {
        waitForCondition(predicate, on: element, in: app,
                         until: ProcessInfo.processInfo.systemUptime + timeout)
    }

    @MainActor private func waitForCondition(_ predicate: NSPredicate, on element: XCUIElement,
                                             in app: XCUIApplication, until deadline: TimeInterval,
                                             checkingPasswordPrompt: Bool = true) -> XCTWaiter.Result {
        while true {
            var remaining = deadline - ProcessInfo.processInfo.systemUptime
            guard remaining > 0 else { return .timedOut }
            if predicate.evaluate(with: element) {
                return ProcessInfo.processInfo.systemUptime < deadline ? .completed : .timedOut
            }
            remaining = deadline - ProcessInfo.processInfo.systemUptime
            guard remaining > 0 else { return .timedOut }
            if checkingPasswordPrompt && mayOfferPasswordSave {
                _ = declineSystemPasswordSavePrompt(in: app, timeout: remaining)
            }
            remaining = deadline - ProcessInfo.processInfo.systemUptime
            guard remaining > 0 else { return .timedOut }
            let condition = XCTNSPredicateExpectation(predicate: predicate, object: element)
            let result = XCTWaiter.wait(for: [condition], timeout: min(0.5, remaining))
            if result != .completed && result != .timedOut { return result }
        }
    }

    @MainActor private func exists(_ element: XCUIElement, in app: XCUIApplication,
                                    timeout: TimeInterval) -> Bool {
        waitForCondition(NSPredicate(format: "exists == true"), on: element, in: app,
                         timeout: timeout) == .completed
    }

    /// Decline only the exact system offer observed in the run9 accessibility tree.
    /// This never handles authentication or saves a synthetic password to a system provider.
    @MainActor @discardableResult
    private func declineSystemPasswordSavePrompt(in app: XCUIApplication, timeout: TimeInterval = 8) -> Bool {
        guard mayOfferPasswordSave else { return false }
        let deadline = ProcessInfo.processInfo.systemUptime + min(8, max(0, timeout))
        let title = "Save Password?"
        let message = "Securely store your password so it’s filled automatically the next time you need it."
        let sheet = app.sheets[title].firstMatch
        guard sheet.exists else { return false }

        let body = sheet.staticTexts[message].firstMatch
        let notNow = sheet.buttons["Not Now"].firstMatch
        let systemSave = sheet.buttons["Save"].firstMatch
        let signature = [(sheet, title), (body, message), (notNow, "Not Now"), (systemSave, "Save")]
        // A title can arrive before its children during presentation. Give the complete
        // known signature the same remaining budget; an unknown form must still fail.
        for (control, label) in signature {
            guard waitForCondition(NSPredicate(format: "exists == true"), on: control, in: app,
                                   until: deadline, checkingPasswordPrompt: false) == .completed,
                  waitForCondition(NSPredicate(format: "label == %@", label), on: control, in: app,
                                   until: deadline, checkingPasswordPrompt: false) == .completed else {
                XCTFail("The Save Password? sheet did not expose its exact known body and buttons within the deadline.")
                return false
            }
        }
        guard waitForCondition(NSPredicate(format: "hittable == true"), on: notNow, in: app,
                               until: deadline, checkingPasswordPrompt: false) == .completed,
              deadline - ProcessInfo.processInfo.systemUptime > 0 else {
            XCTFail("The known system password offer has no reachable Not Now action within the deadline.")
            return false
        }
        // Ordinary activation only. Do not call tap(_:in:), which would check this prompt again.
        notNow.tap()
        let closed = waitForCondition(NSPredicate(format: "exists == false"), on: sheet, in: app,
                                      until: deadline, checkingPasswordPrompt: false)
        XCTAssertEqual(closed, .completed, "The system password offer must disappear after Not Now.")
        return closed == .completed
    }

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
        XCTAssertTrue(exists(app.buttons["atlas.add"].firstMatch, in: app, timeout: 15))
        return app
    }

    @MainActor private func relaunch(_ app: XCUIApplication) {
        app.terminate()
        mayOfferPasswordSave = false
        app.launchArguments.removeAll { $0 == "--atlas-test-reset" }
        app.launch()
        XCTAssertTrue(exists(app.buttons["atlas.add"].firstMatch, in: app, timeout: 15))
    }

    @MainActor private func scrollContext(in app: XCUIApplication, search: Bool = false)
        -> (scroll: XCUIElement, window: XCUIElement, navigation: XCUIElement?, bottom: XCUIElement?)? {
        declineSystemPasswordSavePrompt(in: app)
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
                       bottomBar: context.bottom, requiresHittable: requiresHittable, towardsTop: towardsTop,
                       handlingInterruption: { timeout in
                           self.declineSystemPasswordSavePrompt(in: app, timeout: timeout)
                       })
    }

    @MainActor private func focus(_ field: XCUIElement, in app: XCUIApplication, search: Bool = false,
                                  towardsTop: Bool = false) -> Bool {
        guard let context = scrollContext(in: app, search: search) else { return false }
        return app.atlasFocus(field, in: context.scroll, window: context.window, navigationBar: context.navigation,
                              bottomBar: context.bottom, towardsTop: towardsTop,
                              handlingInterruption: { timeout in
                                  self.declineSystemPasswordSavePrompt(in: app, timeout: timeout)
                              })
    }

    @MainActor private func tap(_ element: XCUIElement, in app: XCUIApplication) {
        XCTAssertTrue(exists(element, in: app, timeout: 10))
        let readyDeadline = ProcessInfo.processInfo.systemUptime + 8
        let ready = waitForCondition(NSPredicate(format: "hittable == true"), on: element, in: app,
                                     until: readyDeadline)
        XCTAssertEqual(ready, .completed, "The credential control must be reachable in the active screen.")
        element.tap()
        declineSystemPasswordSavePrompt(in: app, timeout: max(0, readyDeadline - ProcessInfo.processInfo.systemUptime))
    }

    @MainActor private func fill(_ identifier: String, with value: String, in app: XCUIApplication, towardsTop: Bool = false) {
        let field = app.textFields[identifier].firstMatch
        guard focus(field, in: app, search: identifier == "atlas.search.field", towardsTop: towardsTop) else { return }
        declineSystemPasswordSavePrompt(in: app)
        field.atlasReplaceText(with: value)
        declineSystemPasswordSavePrompt(in: app)
    }

    @MainActor private func dismissKeyboard(_ app: XCUIApplication) {
        declineSystemPasswordSavePrompt(in: app)
        if app.keyboards.firstMatch.exists {
            tap(app.buttons["收起键盘"].firstMatch, in: app)
            let gone = waitForCondition(NSPredicate(format: "exists == false"), on: app.keyboards.firstMatch,
                                        in: app, timeout: 8)
            XCTAssertEqual(gone, .completed)
        }
    }

    @MainActor private func choose(_ option: String, for title: String, in app: XCUIApplication, towardsTop: Bool = false) {
        let row = app.buttons[title].firstMatch
        reach(row, in: app, towardsTop: towardsTop)
        tap(row, in: app)
        tap(app.buttons[option].firstMatch, in: app)
        XCTAssertEqual(row.value as? String, option)
    }

    @MainActor private func maskedValue(_ app: XCUIApplication) -> String {
        let field = app.secureTextFields["atlas.account.secret"].firstMatch
        reach(field, in: app)
        // A placeholder or an empty field must never be mistaken for a retained password.
        let masked = waitForCondition(NSPredicate(format: "value MATCHES %@", "[•●*]+"), on: field,
                                      in: app, timeout: 8)
        XCTAssertEqual(masked, .completed,
                       "The existing draft password must have a nonempty secure mask.")
        let value = field.value as? String ?? ""
        XCTAssertFalse(value.isEmpty)
        XCTAssertNotEqual(value, field.placeholderValue)
        return value
    }

    @MainActor private func beginAccount(_ username: String, in app: XCUIApplication) -> String {
        tap(app.buttons["atlas.add"].firstMatch, in: app)
        tap(app.buttons["atlas.new.account"].firstMatch, in: app)
        XCTAssertTrue(exists(app.navigationBars["新建账户"].firstMatch, in: app, timeout: 10))
        fill("atlas.account.platformName", with: "Google", in: app)
        fill("atlas.account.username", with: username, in: app)
        dismissKeyboard(app)
        let more = app.buttons["atlas.editor.more"].firstMatch
        reach(more, in: app)
        tap(more, in: app)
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
        declineSystemPasswordSavePrompt(in: app)
        mayOfferPasswordSave = true
        field.typeText(syntheticSecret)
        declineSystemPasswordSavePrompt(in: app)
        dismissKeyboard(app)
        return maskedValue(app)
    }

    @MainActor private func save(_ app: XCUIApplication) {
        declineSystemPasswordSavePrompt(in: app)
        let bar = app.navigationBars["新建账户"].firstMatch
        let save = bar.buttons["atlas.editor.save"].firstMatch
        XCTAssertTrue(save.isEnabled)
        // A late system sheet can steal a tap between isHittable and event delivery.
        // Recheck at the action boundary and never submit a second time.
        declineSystemPasswordSavePrompt(in: app)
        tap(save, in: app)
        let closed = waitForCondition(NSPredicate(format: "exists == false"), on: app.buttons["atlas.editor.save"].firstMatch, in: app, timeout: 10)
        XCTAssertEqual(closed, .completed)
        XCTAssertTrue(exists(app.buttons["atlas.add"].firstMatch, in: app, timeout: 10))
    }

    @MainActor private func openSavedAccount(_ username: String, in app: XCUIApplication) {
        declineSystemPasswordSavePrompt(in: app)
        app.atlasSelectTab("搜索")
        declineSystemPasswordSavePrompt(in: app)
        fill("atlas.search.field", with: username, in: app)
        declineSystemPasswordSavePrompt(in: app)
        app.textFields["atlas.search.field"].firstMatch.typeText("\n")
        declineSystemPasswordSavePrompt(in: app)
        let results = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "atlas.search.accountResult."))
        XCTAssertTrue(exists(results.firstMatch, in: app, timeout: 10))
        XCTAssertEqual(results.count, 1, "Saving the draft must create exactly one account.")
        tap(results.firstMatch, in: app)
        XCTAssertTrue(exists(app.navigationBars[username].firstMatch, in: app, timeout: 10))
        detailTitle = username
    }

    @MainActor private func clearPrompt(_ app: XCUIApplication) -> XCUIElement {
        let clear = app.buttons["清除密码"].firstMatch
        reach(clear, in: app)
        tap(clear, in: app)
        let popover = app.popovers.firstMatch
        XCTAssertTrue(exists(popover, in: app, timeout: 8))
        XCTAssertTrue(exists(popover.buttons["清除密码"].firstMatch, in: app, timeout: 8))
        XCTAssertTrue(app.staticTexts["保存此表单后生效。切换登录方式不会自动删除密码。"].firstMatch.exists)
        return popover
    }

    @MainActor private func cancelClearPrompt(_ popover: XCUIElement, in app: XCUIApplication) {
        declineSystemPasswordSavePrompt(in: app)
        let cancel = popover.buttons["取消"].firstMatch
        if cancel.exists && cancel.isHittable {
            tap(cancel, in: app)
        } else {
            // iOS 26 can omit a cancel-role button. Dismiss the actual native popover outside its bounds.
            let dismissRegion = app.otherElements["PopoverDismissRegion"].firstMatch
            XCTAssertTrue(exists(dismissRegion, in: app, timeout: 8))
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
            declineSystemPasswordSavePrompt(in: app)
        }
        let gone = waitForCondition(NSPredicate(format: "exists == false"), on: popover, in: app, timeout: 8)
        XCTAssertEqual(gone, .completed)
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
        // Finish the native password interaction before opening a new keyboard.
        // This also checks that collapsing and reopening details preserves the draft.
        let more = app.buttons["atlas.editor.more"].firstMatch
        reach(more, in: app, towardsTop: true)
        tap(more, in: app)
        let password = app.secureTextFields["atlas.account.secret"].firstMatch
        XCTAssertEqual(waitForCondition(NSPredicate(format: "exists == false"), on: password,
                                        in: app, timeout: 8), .completed)
        fill("atlas.account.platformName", with: "Changed Provider", in: app, towardsTop: true)
        dismissKeyboard(app)
        reach(more, in: app)
        tap(more, in: app)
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
        tap(clear, in: app)
        let closed = waitForCondition(NSPredicate(format: "exists == false"), on: confirmation, in: app, timeout: 8)
        XCTAssertEqual(closed, .completed)
        let removed = waitForCondition(NSPredicate(format: "exists == false"),
                                       on: app.secureTextFields["atlas.account.secret"].firstMatch, in: app, timeout: 8)
        XCTAssertEqual(removed, .completed,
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
