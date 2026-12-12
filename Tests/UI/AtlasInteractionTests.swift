import XCTest

/// Actual UI operations with synthetic data in an isolated disk-backed session.
/// Relaunch keeps the same session and does not reset previously saved records.
final class AtlasInteractionTests: XCTestCase {
    private let session = UUID().uuidString

    override func setUpWithError() throws { continueAfterFailure = false }

    @MainActor private func launch(onboarded: Bool = true, largeText: Bool = false, seedCount: Int = 0) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = [
            "--atlas-ui-test", "--atlas-test-session", session, "--atlas-test-reset",
            "-atlas.onboarded", onboarded ? "YES" : "NO",
            "-atlas.requireUnlock", "NO", "-atlas.mask", "NO"
        ]
        if seedCount > 0 { app.launchArguments += ["--atlas-test-seed-count", String(seedCount)] }
        if largeText { app.launchArguments += ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"] }
        app.launch()
        return app
    }

    @MainActor private func relaunch(_ app: XCUIApplication) {
        app.terminate()
        app.launchArguments.removeAll { $0 == "--atlas-test-reset" }
        app.launch()
        XCTAssertTrue(app.buttons["atlas.add"].firstMatch.waitForExistence(timeout: 15))
    }

    @MainActor private func tap(_ element: XCUIElement, in app: XCUIApplication, scroll: Bool = false) {
        if scroll {
            // Lazy containers do not expose offscreen children to XCTest.
            for _ in 0..<10 {
                if element.exists && element.isHittable { break }
                app.swipeUp()
            }
        }
        XCTAssertTrue(element.exists || element.waitForExistence(timeout: 10))
        if !element.isHittable {
            let reachable = XCTNSPredicateExpectation(predicate: NSPredicate(format: "hittable == true"), object: element)
            XCTAssertEqual(XCTWaiter.wait(for: [reachable], timeout: 8), .completed, "Unreachable control: \(element.identifier)")
        }
        element.tap()
    }

    @MainActor private func reveal(_ element: XCUIElement, in app: XCUIApplication, towardsTop: Bool = false) {
        // Short drags keep small rows reachable at the largest accessibility size.
        for _ in 0..<10 {
            if element.exists && element.isHittable { break }
            let start = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: towardsTop ? 0.35 : 0.70))
            let end = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: towardsTop ? 0.60 : 0.45))
            start.press(forDuration: 0.05, thenDragTo: end)
        }
        XCTAssertTrue(element.exists || element.waitForExistence(timeout: 8))
        XCTAssertTrue(element.isHittable, "Offscreen control or row: \(element.identifier)")
    }

    @MainActor private func fill(_ identifier: String, _ value: String, in app: XCUIApplication) {
        let field = app.textFields[identifier].firstMatch
        tap(field, in: app, scroll: true)
        let submits = value.hasSuffix("\n")
        field.atlasReplaceText(with: submits ? String(value.dropLast()) : value)
        if submits { field.typeText("\n") }
    }

    @MainActor private func begin(_ kind: String, in app: XCUIApplication) {
        tap(app.buttons["atlas.add"].firstMatch, in: app)
        tap(app.buttons["atlas.new." + kind].firstMatch, in: app, scroll: true)
        XCTAssertTrue(app.buttons["atlas.editor.save"].waitForExistence(timeout: 10))
    }

    @MainActor private func save(_ app: XCUIApplication, continueAdding: Bool = false) {
        let button = app.buttons[continueAdding ? "atlas.editor.saveContinue" : "atlas.editor.save"].firstMatch
        XCTAssertTrue(button.isEnabled)
        tap(button, in: app)
        if !continueAdding {
            let closed = XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == false"), object: app.buttons["atlas.editor.save"])
            XCTAssertEqual(XCTWaiter.wait(for: [closed], timeout: 10), .completed)
        }
    }

    @MainActor private func search(_ text: String, in app: XCUIApplication) {
        app.atlasSelectTab("搜索")
        let field = app.textFields["atlas.search.field"].firstMatch
        tap(field, in: app)
        field.atlasReplaceText(with: text)
        field.typeText("\n")
    }

    @MainActor private func topButton(_ identifier: String, in app: XCUIApplication) -> XCUIElement {
        // Presented sheets and confirmation dialogs can retain covered or parent AX nodes.
        let candidates = app.buttons.matching(identifier: identifier).allElementsBoundByIndex
        return candidates.last(where: { $0.isHittable }) ?? candidates.last ?? app.buttons[identifier].firstMatch
    }

    @MainActor private func waitForHittableButton(_ identifier: String, in app: XCUIApplication, timeout: TimeInterval) -> Bool {
        let deadline = Date().addingTimeInterval(timeout)
        repeat {
            // Re-resolve on each poll: dismissal changes both the number and order of matching buttons.
            if app.buttons.matching(identifier: identifier).allElementsBoundByIndex.contains(where: { $0.exists && $0.isHittable }) {
                return true
            }
            Thread.sleep(forTimeInterval: 0.1)
        } while Date() < deadline
        return false
    }

    @MainActor private func result(_ kind: String, in app: XCUIApplication) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "atlas.search." + kind + "Result.")).firstMatch
    }

    @MainActor private func snapshot(_ name: String, app: XCUIApplication) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    @MainActor private func closeDetail(_ app: XCUIApplication) {
        tap(topButton("完成", in: app), in: app)
        XCTAssertTrue(app.buttons["atlas.add"].firstMatch.waitForExistence(timeout: 10))
    }

    @MainActor private func closeTypePickerIfShown(_ app: XCUIApplication) {
        let cancel = app.buttons["atlas.add.cancel"]
        if cancel.waitForExistence(timeout: 3) { tap(cancel, in: app) }
    }

    @MainActor private func dismissNodeKeyboard(_ app: XCUIApplication) {
        let keyboard = app.keyboards.firstMatch
        XCTAssertTrue(keyboard.exists || keyboard.waitForExistence(timeout: 8))
        tap(app.buttons["收起键盘"].firstMatch, in: app)
        if !keyboard.exists { return }
        let hidden = XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == false"), object: keyboard)
        XCTAssertEqual(XCTWaiter.wait(for: [hidden], timeout: 8), .completed,
                       "Dismiss the number pad before scrolling or adding another node.")
    }

    /// Preserves baseline two-email/search coverage and performs a real cancel.
    @MainActor func testCoreTabsAndAddCancel() {
        let app = launch()
        begin("email", in: app)
        XCTAssertFalse(app.buttons["atlas.editor.save"].isEnabled)
        fill("atlas.identity.value", "first@example.com", in: app)
        save(app, continueAdding: true)
        let field = app.textFields["atlas.identity.value"]
        XCTAssertTrue(field.waitForExistence(timeout: 8))
        XCTAssertTrue((field.value as? String)?.contains("first@example.com") != true)
        fill("atlas.identity.value", "second@example.com", in: app)
        save(app)
        search("example.com", in: app)
        XCTAssertTrue(app.staticTexts.containing(NSPredicate(format: "label CONTAINS %@", "first@example.com")).firstMatch.waitForExistence(timeout: 8))
        XCTAssertTrue(app.staticTexts.containing(NSPredicate(format: "label CONTAINS %@", "second@example.com")).firstMatch.waitForExistence(timeout: 8))
        for title in ["记录", "关系", "卡包", "搜索"] {
            app.atlasSelectTab(title)
            XCTAssertTrue(app.buttons["atlas.add"].firstMatch.waitForExistence(timeout: 8))
        }
        begin("email", in: app)
        tap(app.buttons["atlas.editor.cancel"], in: app)
        closeTypePickerIfShown(app)
        XCTAssertTrue(app.buttons["atlas.add"].firstMatch.waitForExistence(timeout: 8))
    }

    @MainActor func testFirstLaunchCanSkipWithoutRecords() {
        let app = launch(onboarded: false)
        tap(app.buttons["atlas.onboarding.skip"], in: app)
        XCTAssertTrue(app.buttons["atlas.add"].firstMatch.waitForExistence(timeout: 10))
        snapshot("atlas-empty-home", app: app)
        for title in ["记录", "关系", "搜索", "卡包"] {
            app.atlasSelectTab(title)
            XCTAssertTrue(app.buttons["atlas.add"].firstMatch.waitForExistence(timeout: 8))
        }
        if let index = app.launchArguments.firstIndex(of: "-atlas.onboarded") {
            app.launchArguments.removeSubrange(index..<(index + 2))
        }
        relaunch(app)
        XCTAssertFalse(app.buttons["atlas.onboarding.skip"].exists)
    }

    @MainActor func testNameOnlyAccountAndAsset() {
        let app = launch()
        begin("account", in: app)
        XCTAssertFalse(app.buttons["atlas.editor.save"].isEnabled)
        fill("atlas.account.platformName", "Remembered Service", in: app)
        save(app)
        search("Remembered Service", in: app)
        tap(result("account", in: app), in: app)
        XCTAssertTrue(app.staticTexts["未填用户名"].waitForExistence(timeout: 8))
        snapshot("atlas-name-only-account", app: app)
        closeDetail(app)
        begin("server", in: app)
        fill("atlas.asset.name", "Old Server", in: app)
        save(app)
        search("Old Server", in: app)
        tap(result("asset", in: app), in: app)
        XCTAssertTrue(app.staticTexts["Old Server"].firstMatch.waitForExistence(timeout: 8))
        snapshot("atlas-name-only-asset", app: app)
        closeDetail(app)
        relaunch(app)
        search("Remembered Service", in: app)
        XCTAssertTrue(result("account", in: app).waitForExistence(timeout: 8))
        search("Old Server", in: app)
        XCTAssertTrue(result("asset", in: app).waitForExistence(timeout: 8))
    }

    @MainActor func testConsecutiveAccountsAndAssetsPersistAfterRelaunch() {
        let app = launch()
        begin("account", in: app)
        fill("atlas.account.platformName", "First Service", in: app)
        save(app, continueAdding: true)
        fill("atlas.account.platformName", "Second Service", in: app)
        save(app)
        begin("note", in: app)
        fill("atlas.asset.name", "First Saved Note", in: app)
        save(app, continueAdding: true)
        fill("atlas.asset.name", "Second Saved Note", in: app)
        save(app)
        relaunch(app)
        for name in ["First Service", "Second Service"] {
            search(name, in: app)
            XCTAssertTrue(result("account", in: app).waitForExistence(timeout: 8))
        }
        for name in ["First Saved Note", "Second Saved Note"] {
            search(name, in: app)
            XCTAssertTrue(result("asset", in: app).waitForExistence(timeout: 8))
        }
        snapshot("atlas-relaunch-records", app: app)
    }

    @MainActor func testSavedRecordSurvivesDiscardAndRelaunch() {
        let app = launch()
        begin("note", in: app)
        fill("atlas.asset.name", "Keep Saved Record", in: app)
        save(app, continueAdding: true)
        fill("atlas.asset.name", "Discard Unsaved Record", in: app)
        tap(app.buttons["收起键盘"].firstMatch, in: app)
        let keyboardHidden = XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == false"), object: app.keyboards.firstMatch)
        XCTAssertEqual(XCTWaiter.wait(for: [keyboardHidden], timeout: 8), .completed)
        let navigation = app.navigationBars["新建随手记"].firstMatch
        XCTAssertTrue(navigation.waitForExistence(timeout: 8))
        // Attempt the native sheet dismissal from its navigation area, with no keyboard intercepting the drag.
        let handle = navigation.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        handle.press(forDuration: 0.1, thenDragTo: handle.withOffset(CGVector(dx: 0, dy: app.frame.height * 0.40)))
        XCTAssertTrue(app.buttons["atlas.editor.save"].firstMatch.isHittable)
        XCTAssertEqual(app.textFields["atlas.asset.name"].firstMatch.value as? String, "Discard Unsaved Record")
        // Attempt a native navigation-back edge gesture as well. Dirty capture cannot silently pop.
        let edge = app.coordinate(withNormalizedOffset: CGVector(dx: 0.01, dy: 0.35))
        edge.press(forDuration: 0.1, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.80, dy: 0.35)))
        XCTAssertTrue(navigation.exists)
        XCTAssertTrue(app.buttons["atlas.editor.save"].firstMatch.isHittable)
        XCTAssertEqual(app.textFields["atlas.asset.name"].firstMatch.value as? String, "Discard Unsaved Record")
        snapshot("atlas-dirty-draft-after-gestures", app: app)
        tap(app.buttons["atlas.editor.cancel"], in: app)
        tap(topButton("atlas.editor.discard", in: app), in: app)
        closeTypePickerIfShown(app)
        relaunch(app)
        search("Keep Saved Record", in: app)
        XCTAssertTrue(result("asset", in: app).waitForExistence(timeout: 8))
        search("Discard Unsaved Record", in: app)
        XCTAssertFalse(result("asset", in: app).exists)
    }

    @MainActor func testInlineIdentityAndCancelEdit() {
        let app = launch()
        begin("account", in: app)
        fill("atlas.account.platformName", "Link Later Service", in: app)
        save(app)
        search("Link Later Service", in: app)
        tap(result("account", in: app), in: app)
        tap(app.buttons["atlas.detail.edit"], in: app, scroll: true)
        let more = app.buttons["atlas.editor.more"].firstMatch
        if !app.buttons["atlas.account.addIdentity"].exists { tap(more, in: app, scroll: true) }
        tap(app.buttons["atlas.account.addIdentity"], in: app, scroll: true)
        fill("atlas.inlineIdentity.value", "later@example.com", in: app)
        tap(app.buttons["atlas.inlineIdentity.confirm"], in: app)
        tap(app.buttons["atlas.editor.save"], in: app)
        let linkedEmail = app.staticTexts["later@example.com"].firstMatch
        for _ in 0..<6 {
            if linkedEmail.exists && linkedEmail.isHittable { break }
            app.swipeDown()
        }
        XCTAssertTrue(linkedEmail.waitForExistence(timeout: 8))
        XCTAssertTrue(linkedEmail.isHittable)
        snapshot("atlas-linked-identity", app: app)
        tap(app.buttons["atlas.detail.edit"], in: app, scroll: true)
        fill("atlas.account.username", "must-not-save", in: app)
        tap(app.buttons["atlas.editor.cancel"], in: app)
        tap(topButton("atlas.editor.discard", in: app), in: app)
        XCTAssertFalse(app.staticTexts["must-not-save"].exists)
        closeDetail(app)
        relaunch(app)
        search("later@example.com", in: app)
        XCTAssertTrue(result("identity", in: app).waitForExistence(timeout: 8))
        search("Link Later Service", in: app)
        tap(result("account", in: app), in: app)
        XCTAssertTrue(app.staticTexts["later@example.com"].firstMatch.waitForExistence(timeout: 8))
        XCTAssertFalse(app.staticTexts["must-not-save"].exists)
    }

    @MainActor func testDeleteUndoAndRelaunch() {
        let app = launch()
        begin("note", in: app)
        fill("atlas.asset.name", "Recover Deleted Note", in: app)
        save(app)
        search("Recover Deleted Note", in: app)
        tap(result("asset", in: app), in: app)
        tap(app.buttons["atlas.detail.delete"], in: app, scroll: true)
        tap(app.buttons["删除"].firstMatch, in: app)
        let undo = app.buttons["atlas.undo"]
        XCTAssertTrue(undo.waitForExistence(timeout: 3))
        XCTAssertFalse(result("asset", in: app).exists)
        undo.tap()
        XCTAssertTrue(result("asset", in: app).waitForExistence(timeout: 8))
        snapshot("atlas-delete-undo", app: app)
        relaunch(app)
        search("Recover Deleted Note", in: app)
        XCTAssertTrue(result("asset", in: app).waitForExistence(timeout: 8))
    }

    /// The chooser updates before the graph finishes its collapse and unfold.
    /// A hittable moving chip can still receive the tap at its old position.
    @MainActor private func openRecenteredNode(_ node: XCUIElement, in app: XCUIApplication) {
        let deadline = ProcessInfo.processInfo.systemUptime + 8
        var lastFrame = CGRect.null
        var stationarySince = ProcessInfo.processInfo.systemUptime
        while ProcessInfo.processInfo.systemUptime < deadline {
            let frame = node.exists && node.isHittable ? node.frame : .null
            let now = ProcessInfo.processInfo.systemUptime
            if frame.isEmpty || frame != lastFrame {
                lastFrame = frame
                stationarySince = now
            } else if now - stationarySince >= 0.9 && now < deadline {
                tap(node, in: app)
                return
            }
            RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.15))
        }
        XCTFail("The selected relationship node did not settle into a tappable position.")
    }

    @MainActor func testNestedAccountDeletionUndoRemainsAvailable() {
        let app = launch()
        begin("server", in: app)
        fill("atlas.asset.name", "Nested Undo Server", in: app)
        tap(app.buttons["atlas.editor.more"], in: app, scroll: true)
        tap(app.buttons["atlas.asset.addRelationship"], in: app, scroll: true)
        fill("atlas.inlineAsset.platformName", "Nested Provider", in: app)
        fill("atlas.inlineAsset.username", "nested-user", in: app)
        tap(app.buttons["atlas.inlineAsset.confirm"], in: app)
        save(app)

        app.atlasSelectTab("关系")
        XCTAssertTrue(app.staticTexts["0 联系方式 · 1 账户 · 1 平台 · 1 资产"].waitForExistence(timeout: 8))
        let accountNode = app.buttons["账户，nested-user"]
        let platformNode = app.buttons["平台，Nested Provider"]
        let assetNode = app.buttons["资产，Nested Undo Server"]
        for node in [accountNode, platformNode, assetNode] {
            reveal(node, in: app)
        }
        snapshot("atlas-relationships-without-identity", app: app)
        // The initial account center and both direct neighbors remain operable without an identity.
        tap(accountNode, in: app)
        XCTAssertTrue(app.navigationBars["nested-user"].waitForExistence(timeout: 8))
        closeDetail(app)
        tap(platformNode, in: app)
        XCTAssertTrue(app.buttons["atlas.graph.choose"].label.contains("Nested Provider"))
        openRecenteredNode(platformNode, in: app)
        XCTAssertTrue(app.navigationBars["Nested Provider"].waitForExistence(timeout: 8))
        closeDetail(app)
        tap(assetNode, in: app)
        XCTAssertTrue(app.buttons["atlas.graph.choose"].label.contains("Nested Undo Server"))
        openRecenteredNode(assetNode, in: app)
        XCTAssertTrue(app.navigationBars["Nested Undo Server"].waitForExistence(timeout: 8))
        closeDetail(app)

        search("Nested Undo Server", in: app)
        tap(result("asset", in: app), in: app)
        tap(app.buttons["atlas.asset.accountLink"], in: app, scroll: true)
        tap(topButton("atlas.detail.delete", in: app), in: app, scroll: true)
        tap(topButton("删除", in: app), in: app)
        // Deletion first renames the account title, then dismisses its sheet. Wait for the actual
        // presenting asset to become interactive, without using the disappearing account title.
        let assetReady = XCTNSPredicateExpectation(predicate: NSPredicate(format: "hittable == true"), object: app.navigationBars["Nested Undo Server"])
        XCTAssertEqual(XCTWaiter.wait(for: [assetReady], timeout: 8), .completed)
        let linkRemoved = XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == false"), object: app.buttons["atlas.asset.accountLink"])
        XCTAssertEqual(XCTWaiter.wait(for: [linkRemoved], timeout: 8), .completed)
        XCTAssertTrue(waitForHittableButton("atlas.undo", in: app, timeout: 8), "Deletion must expose a current, tappable undo action.")
        Thread.sleep(forTimeInterval: 6) // Regression: the former root-only banner vanished after 5 seconds.
        let survivingUndo = topButton("atlas.undo", in: app)
        XCTAssertTrue(survivingUndo.waitForExistence(timeout: 8))
        XCTAssertTrue(survivingUndo.isHittable)
        XCTAssertFalse(app.buttons["atlas.asset.accountLink"].exists)
        tap(survivingUndo, in: app)
        XCTAssertTrue(app.buttons["atlas.asset.accountLink"].waitForExistence(timeout: 8))
        snapshot("atlas-nested-delete-undo", app: app)
        closeDetail(app)
        relaunch(app)
        search("Nested Undo Server", in: app)
        tap(result("asset", in: app), in: app)
        tap(app.buttons["atlas.asset.accountLink"], in: app, scroll: true)
        XCTAssertTrue(app.staticTexts["nested-user"].firstMatch.waitForExistence(timeout: 8))
    }

    @MainActor func testCompactLayoutAndLargeText() {
        let app = launch(largeText: true, seedCount: 60)
        search("Seed Asset 060", in: app)
        XCTAssertTrue(result("asset", in: app).waitForExistence(timeout: 8))
        snapshot("atlas-large-data-search", app: app)

        app.atlasSelectTab("记录")
        tap(app.buttons["资产"].firstMatch, in: app)
        fill("atlas.records.query", "Seed Asset 060\n", in: app)
        let records = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "atlas.record."))
        let selectedRecord = records.matching(NSPredicate(format: "label CONTAINS %@", "Seed Asset 060")).firstMatch
        reveal(selectedRecord, in: app)
        XCTAssertEqual(records.count, 1)
        snapshot("atlas-records-search", app: app)

        reveal(app.textFields["atlas.records.query"], in: app, towardsTop: true)
        tap(app.buttons["全部状态"].firstMatch, in: app)
        tap(app.buttons["已注销"].firstMatch, in: app)
        let noResults = app.staticTexts["没有匹配的记录"]
        reveal(noResults, in: app)
        XCTAssertEqual(records.count, 0)
        snapshot("atlas-records-filter-empty", app: app)

        reveal(app.buttons["重置"], in: app, towardsTop: true)
        tap(app.buttons["重置"], in: app)
        let query = app.textFields["atlas.records.query"]
        XCTAssertTrue(query.value as? String == "" || query.value as? String == query.placeholderValue)
        XCTAssertTrue(app.buttons["全部状态"].exists)
        XCTAssertFalse(app.buttons["重置"].exists)
        XCTAssertFalse(noResults.exists)
        tap(app.buttons["最近添加"].firstMatch, in: app)
        tap(app.buttons["名称顺序"].firstMatch, in: app)
        XCTAssertTrue(app.buttons["名称顺序"].waitForExistence(timeout: 8))
        let firstSorted = records.element(boundBy: 0)
        reveal(firstSorted, in: app)
        XCTAssertTrue(firstSorted.label.contains("Seed Asset 001"))
        let secondSorted = records.element(boundBy: 1)
        reveal(secondSorted, in: app)
        XCTAssertTrue(secondSorted.label.contains("Seed Asset 002"))
        snapshot("atlas-records-name-sort", app: app)

        begin("note", in: app)
        fill("atlas.asset.name", "Large Text New Record With A Long Name", in: app)
        XCTAssertTrue(app.buttons["atlas.editor.save"].isHittable)
        XCTAssertTrue(app.buttons["atlas.editor.cancel"].isHittable)
        snapshot("atlas-large-text-editor", app: app)
        save(app)
        search("Large Text New Record", in: app)
        XCTAssertTrue(result("asset", in: app).waitForExistence(timeout: 8))
        relaunch(app)
        search("Large Text New Record", in: app)
        XCTAssertTrue(result("asset", in: app).waitForExistence(timeout: 8))
    }

    @MainActor func testServerNodeDeletionPreservesRemainingPortsAndRelaunch() {
        let app = launch()
        begin("server", in: app)
        fill("atlas.asset.name", "Node Deletion Server", in: app)
        save(app)
        search("Node Deletion Server", in: app)
        tap(result("asset", in: app), in: app)
        tap(app.buttons["atlas.detail.edit"], in: app, scroll: true)

        let portPrefix = "atlas.node.port."
        var portIdentifiers: [String] = []
        for port in ["10001", "10002", "10003"] {
            tap(app.buttons["atlas.node.add"], in: app, scroll: true)
            let newPort = app.textFields.matching(NSPredicate(format: "identifier BEGINSWITH %@ AND NOT (identifier IN %@)", argumentArray: [portPrefix, portIdentifiers])).firstMatch
            reveal(newPort, in: app)
            XCTAssertTrue(newPort.identifier.hasPrefix(portPrefix))
            portIdentifiers.append(newPort.identifier)
            fill(newPort.identifier, port, in: app)
            dismissNodeKeyboard(app)
        }
        XCTAssertEqual(Set(portIdentifiers).count, 3)
        let deleteIdentifiers = portIdentifiers.map { "atlas.node.delete." + String($0.dropFirst(portPrefix.count)) }
        let middleDelete = app.buttons[deleteIdentifiers[1]]
        reveal(middleDelete, in: app, towardsTop: true)
        tap(middleDelete, in: app)
        XCTAssertFalse(app.textFields[portIdentifiers[1]].exists)
        let firstPort = app.textFields[portIdentifiers[0]]
        let lastPort = app.textFields[portIdentifiers[2]]
        reveal(firstPort, in: app, towardsTop: true)
        XCTAssertEqual(firstPort.value as? String, "10001")
        reveal(lastPort, in: app)
        XCTAssertEqual(lastPort.value as? String, "10003")
        snapshot("atlas-node-delete-middle", app: app)

        // Editing the surviving last row also verifies its binding still addresses the same UUID.
        fill(portIdentifiers[2], "10033", in: app)
        dismissNodeKeyboard(app)
        reveal(firstPort, in: app, towardsTop: true)
        XCTAssertEqual(firstPort.value as? String, "10001")
        reveal(app.buttons[deleteIdentifiers[0]], in: app, towardsTop: true)
        tap(app.buttons[deleteIdentifiers[0]], in: app)
        XCTAssertFalse(firstPort.exists)
        reveal(lastPort, in: app)
        XCTAssertEqual(lastPort.value as? String, "10033")
        reveal(app.buttons[deleteIdentifiers[2]], in: app, towardsTop: true)
        tap(app.buttons[deleteIdentifiers[2]], in: app)
        XCTAssertEqual(app.textFields.matching(NSPredicate(format: "identifier BEGINSWITH %@", portPrefix)).count, 0)
        XCTAssertTrue(app.staticTexts["节点 · 0"].waitForExistence(timeout: 8))
        save(app)
        closeDetail(app)

        relaunch(app)
        search("Node Deletion Server", in: app)
        tap(result("asset", in: app), in: app)
        XCTAssertTrue(app.navigationBars["Node Deletion Server"].waitForExistence(timeout: 8))
        tap(app.buttons["atlas.detail.edit"], in: app, scroll: true)
        reveal(app.buttons["atlas.node.add"], in: app)
        XCTAssertTrue(app.staticTexts["节点 · 0"].exists)
        XCTAssertEqual(app.textFields.matching(NSPredicate(format: "identifier BEGINSWITH %@", portPrefix)).count, 0)
        snapshot("atlas-nodes-empty-after-relaunch", app: app)
        tap(app.buttons["atlas.editor.cancel"], in: app)
        closeDetail(app)
    }
}
