import XCTest

/// Remaining acceptance evidence from real controls in an isolated, synthetic UI-test vault.
/// The notes fixture establishes persisted input data; it does not stand in for editor interaction.
final class AtlasCompletionInteractionTests: XCTestCase {
    private let session = UUID().uuidString

    override func setUpWithError() throws {
        continueAfterFailure = false
        executionTimeAllowance = 180
    }

    @MainActor private func launch(extraArguments: [String]) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = [
            "--atlas-ui-test", "--atlas-test-session", session, "--atlas-test-reset",
            "-atlas.onboarded", "YES", "-atlas.requireUnlock", "NO", "-atlas.mask", "NO"
        ] + extraArguments
        app.launch()
        XCTAssertTrue(app.buttons["atlas.add"].firstMatch.waitForExistence(timeout: 15))
        return app
    }

    @MainActor private func relaunch(_ app: XCUIApplication) {
        app.terminate()
        app.launchArguments.removeAll {
            $0 == "--atlas-test-reset" || $0 == "--atlas-test-fail-first-save"
                || $0 == "--atlas-test-completeness-fixture"
        }
        app.launch()
        XCTAssertTrue(app.buttons["atlas.add"].firstMatch.waitForExistence(timeout: 15))
    }

    @MainActor private func tap(_ element: XCUIElement) {
        XCTAssertTrue(element.waitForExistence(timeout: 10), "Missing control: \(element.identifier)")
        let reachable = XCTNSPredicateExpectation(predicate: NSPredicate(format: "hittable == true"), object: element)
        XCTAssertEqual(XCTWaiter.wait(for: [reachable], timeout: 8), .completed,
                       "Unreachable control: \(element.identifier)")
        element.tap()
    }

    @MainActor private func snapshot(_ name: String, app: XCUIApplication) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    @MainActor private func search(_ query: String, in app: XCUIApplication) {
        app.atlasSelectTab("搜索")
        let field = app.textFields["atlas.search.field"].firstMatch
        tap(field)
        field.atlasReplaceText(with: query)
        field.typeText("\n")
        let keyboardClosed = XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "exists == false"), object: app.keyboards.firstMatch
        )
        XCTAssertEqual(XCTWaiter.wait(for: [keyboardClosed], timeout: 8), .completed)
    }

    @MainActor private func openPlatformLibrary(_ app: XCUIApplication) {
        app.atlasSelectTab("记录")
        tap(app.buttons["平台"].firstMatch)
        let library = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "平台库 ·")).firstMatch
        tap(library)
        let field = app.textFields["搜平台名或域名"].firstMatch
        tap(field)
        field.atlasReplaceText(with: "Google")
    }

    @MainActor private func revealPlatformRow(_ element: XCUIElement, in app: XCUIApplication) {
        if element.exists && element.isHittable { return }
        let list = app.scrollViews["atlas.library.list"].firstMatch
        XCTAssertTrue(list.waitForExistence(timeout: 8))
        for _ in 0..<6 {
            if element.exists && element.isHittable { break }
            let listFrame = list.frame
            let visible = listFrame.intersection(app.frame)
            var bottom = visible.maxY
            let keyboard = app.keyboards.firstMatch
            if keyboard.exists && keyboard.frame.intersects(visible) {
                bottom = min(bottom, keyboard.frame.minY)
            }
            let height = bottom - visible.minY
            guard !visible.isNull, visible.width > 0, height > 44 else {
                XCTFail("The platform list has no safe visible drag area above the keyboard.")
                return
            }
            // Both points stay inside the actual list viewport, strictly above any keyboard.
            let start = list.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(
                dx: visible.midX - listFrame.minX,
                dy: visible.minY + height * 0.78 - listFrame.minY
            ))
            let end = list.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(
                dx: visible.midX - listFrame.minX,
                dy: visible.minY + height * 0.35 - listFrame.minY
            ))
            start.press(forDuration: 0.05, thenDragTo: end)
        }
        XCTAssertTrue(element.waitForExistence(timeout: 8))
        XCTAssertTrue(element.isHittable, "The platform row must be reachable after bounded real scrolling.")
    }

    @MainActor func testPlatformLibraryFirstWriteFailureShowsErrorAndRetryPersistsAfterRelaunch() {
        // No fixture or seed argument: the failed preset addition must be the first live write.
        let app = launch(extraArguments: ["--atlas-test-fail-first-save"])
        openPlatformLibrary(app)
        let addGoogle = app.buttons["添加 Google"].firstMatch
        let addedGoogle = app.buttons["Google，已添加"].firstMatch
        XCTAssertFalse(addedGoogle.exists)
        revealPlatformRow(addGoogle, in: app)
        tap(addGoogle)

        let alert = app.alerts["操作未完成"].firstMatch
        XCTAssertTrue(alert.waitForExistence(timeout: 10))
        XCTAssertTrue(alert.staticTexts.containing(NSPredicate(
            format: "label CONTAINS %@", "合成测试：模拟存储写入失败，请重试"
        )).firstMatch.exists)
        snapshot("atlas-platform-library-save-failure", app: app)
        tap(alert.buttons["知道了"].firstMatch)

        revealPlatformRow(addGoogle, in: app)
        XCTAssertTrue(addGoogle.waitForExistence(timeout: 8))
        XCTAssertTrue(addGoogle.isEnabled, "A failed preset addition must remain available for retry.")
        XCTAssertFalse(addedGoogle.exists, "The failed write must not show the already-added state.")
        tap(addGoogle)
        XCTAssertTrue(addedGoogle.waitForExistence(timeout: 8))
        XCTAssertFalse(addedGoogle.isEnabled, "Only the successful retry may mark the preset as already added.")
        XCTAssertFalse(addGoogle.exists)
        XCTAssertFalse(alert.exists)
        tap(app.navigationBars.buttons["关闭"].firstMatch)

        relaunch(app)
        search("Google", in: app)
        let results = app.buttons.matching(NSPredicate(
            format: "identifier BEGINSWITH %@", "atlas.search.platformResult."
        ))
        XCTAssertTrue(results.firstMatch.waitForExistence(timeout: 10))
        XCTAssertEqual(results.count, 1, "Failure and retry must persist exactly one platform.")
        tap(results.firstMatch)
        XCTAssertTrue(app.navigationBars["Google"].firstMatch.waitForExistence(timeout: 8))
        snapshot("atlas-platform-library-retry-relaunch", app: app)
    }

    @MainActor private func isFullyVisible(_ element: XCUIElement, within viewport: CGRect) -> Bool {
        guard element.exists, element.isHittable else { return false }
        let frame = element.frame
        return frame.width > 0 && frame.height > 0
            && frame.minX >= viewport.minX && frame.maxX <= viewport.maxX
            && frame.minY >= viewport.minY && frame.maxY <= viewport.maxY
    }

    @MainActor private func readEntireNote(_ expected: String, title: String, screenshot: String, in app: XCUIApplication) {
        let navigation = app.navigationBars[title].firstMatch
        XCTAssertTrue(navigation.waitForExistence(timeout: 8))
        let note = app.staticTexts["atlas.notes.content"].firstMatch
        XCTAssertTrue(note.waitForExistence(timeout: 8))
        XCTAssertEqual(note.label, expected)
        let copy = app.buttons["atlas.notes.copy"].firstMatch
        let scroll = app.scrollViews.containing(.staticText, identifier: "atlas.notes.content").firstMatch
        XCTAssertTrue(scroll.waitForExistence(timeout: 8))

        func viewport() -> CGRect {
            let visible = scroll.frame.intersection(app.frame)
            let top = max(visible.minY, navigation.frame.maxY)
            return CGRect(x: visible.minX, y: top, width: visible.width,
                          height: max(0, visible.maxY - top))
        }

        for _ in 0..<8 {
            let visible = viewport()
            if isFullyVisible(note, within: visible) && isFullyVisible(copy, within: visible) { break }
            // Scroll the actual detail, never a background page or the sheet's drag handle.
            let towardsTop = note.frame.minY < visible.minY && note.frame.maxY <= visible.maxY
            let start = scroll.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: towardsTop ? 0.40 : 0.72))
            let end = scroll.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: towardsTop ? 0.64 : 0.45))
            start.press(forDuration: 0.05, thenDragTo: end)
        }

        XCTAssertEqual(note.label, expected)
        XCTAssertTrue(isFullyVisible(note, within: viewport()),
                      "Every line, including the final marker, must lie within the visible detail viewport.")
        XCTAssertTrue(isFullyVisible(copy, within: viewport()),
                      "The control below the complete note must also be visible, rather than clipping its last line.")
        XCTAssertGreaterThanOrEqual(copy.frame.minY, note.frame.maxY)
        // This image is retained for direct inspection of the visible final line; AX text alone is not a visual pass.
        snapshot(screenshot, app: app)
        tap(navigation.buttons["完成"].firstMatch)
        let detailClosed = XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == false"), object: navigation)
        XCTAssertEqual(XCTWaiter.wait(for: [detailClosed], timeout: 8), .completed)
    }

    @MainActor func testAccountPlatformAndContactLongNotesRemainReadableAfterRelaunch() {
        let app = launch(extraArguments: ["--atlas-test-completeness-fixture"])
        // Remove both reset and fixture arguments: the views below must read the already persisted records.
        relaunch(app)
        let cases: [(kind: String, id: String, query: String, title: String, prefix: String, end: String, screenshot: String)] = [
            ("account", "10000000-0000-4000-8000-000000000004", "private-account-42", "private-account-42",
             "Account", "ACCOUNT NOTE END", "atlas-account-long-note-end"),
            ("platform", "10000000-0000-4000-8000-000000000001", "Google", "Google",
             "Platform", "PLATFORM NOTE END", "atlas-platform-long-note-end"),
            ("identity", "10000000-0000-4000-8000-000000000002", "private-owner@example.com", "邮箱",
             "Contact", "CONTACT NOTE END", "atlas-contact-long-note-end")
        ]
        for item in cases {
            search(item.query, in: app)
            let record = app.buttons["atlas.search.\(item.kind)Result.\(item.id)"].firstMatch
            tap(record)
            let lines = (1...7).map { "\(item.prefix) note line \($0)" } + [item.end]
            readEntireNote(lines.joined(separator: "\n"), title: item.title, screenshot: item.screenshot, in: app)
        }
    }
}
