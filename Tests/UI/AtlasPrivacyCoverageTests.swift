import XCTest

/// Covers the remaining privacy surfaces with synthetic, unlabelled contact records.
/// The test process uses an isolated vault and never opens credentials or device authentication.
final class AtlasPrivacyCoverageTests: XCTestCase {
    private let session = UUID().uuidString
    private let maskedEmail = "pr•••@e•••"
    private let maskedPhone = "••• •••• 2222"
    private let maskedUsername = "p••••••"
    private let privateIdentifiers = [
        "private-owner@example.com", "+86 138 0000 2222", "13800002222", "8613800002222", "private-account-42"
    ]

    override func setUpWithError() throws { continueAfterFailure = false }

    @MainActor private func launch(assets: Bool = false) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = [
            "--atlas-ui-test", "--atlas-test-session", session, "--atlas-test-reset",
            "--atlas-test-completeness-fixture",
            "-atlas.onboarded", "YES", "-atlas.requireUnlock", "NO", "-atlas.mask", "YES"
        ]
        if assets { app.launchArguments.append("--atlas-test-privacy-assets") }
        app.launch()
        XCTAssertTrue(app.buttons["atlas.add"].firstMatch.waitForExistence(timeout: 15))
        return app
    }

    @MainActor private func reach(_ element: XCUIElement, in app: XCUIApplication, towardsTop: Bool = false,
                                  file: StaticString = #filePath, line: UInt = #line) {
        for _ in 0..<8 {
            if element.exists && element.isHittable { break }
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: towardsTop ? 0.35 : 0.70))
                .press(forDuration: 0.05,
                       thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: towardsTop ? 0.60 : 0.43)))
        }
        XCTAssertTrue(element.waitForExistence(timeout: 8), "Missing control: \(element.identifier)", file: file, line: line)
        XCTAssertTrue(element.isHittable, "Unreachable control: \(element.identifier)", file: file, line: line)
    }

    @MainActor private func tap(_ element: XCUIElement, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(element.waitForExistence(timeout: 10), file: file, line: line)
        let ready = XCTNSPredicateExpectation(predicate: NSPredicate(format: "hittable == true"), object: element)
        XCTAssertEqual(XCTWaiter.wait(for: [ready], timeout: 8), .completed, file: file, line: line)
        element.tap()
    }

    @MainActor private func assertPrivateIdentifiersHidden(_ app: XCUIApplication,
                                                          file: StaticString = #filePath, line: UInt = #line) {
        // Values matter as well as labels: selection menus expose the selected account as an AX value.
        for raw in privateIdentifiers {
            let exposed = app.descendants(matching: .any)
                .matching(NSPredicate(format: "label CONTAINS %@ OR value CONTAINS %@", raw, raw)).firstMatch
            XCTAssertFalse(exposed.exists, "An original private identifier is exposed in the accessibility tree.",
                           file: file, line: line)
        }
    }

    @MainActor private func snapshot(_ name: String, app: XCUIApplication) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    @MainActor func testMaskedOverviewShowsUnlabelledEmailAndPhoneWithoutRawValues() {
        let app = launch()
        let initialCard = app.buttons["atlas.wallet.identity.10000000-0000-4000-8000-000000000002"].firstMatch
        XCTAssertTrue(initialCard.waitForExistence(timeout: 10))
        XCTAssertTrue(initialCard.isHittable, "The initial email card must be visible before any navigation.")
        XCTAssertEqual(initialCard.value as? String, "当前卡片")
        XCTAssertTrue(initialCard.label.contains(maskedEmail), "Cold launch must already expose only the masked email.")
        XCTAssertFalse(initialCard.label.contains("private-owner@example.com"))
        assertPrivateIdentifiersHidden(app)
        app.atlasSelectTab("关系")
        tap(app.buttons["概览"].firstMatch)

        let heading = app.staticTexts["关联较多的联系方式"].firstMatch
        reach(heading, in: app)
        let email = app.staticTexts[maskedEmail].firstMatch
        let phone = app.staticTexts[maskedPhone].firstMatch
        reach(email, in: app)
        reach(phone, in: app)
        XCTAssertEqual(email.label, maskedEmail)
        XCTAssertEqual(phone.label, maskedPhone)
        XCTAssertTrue(email.isHittable, "The unlabelled email must be visible in the overview contact list.")
        XCTAssertTrue(phone.isHittable, "The unlabelled phone must be visible in the overview contact list.")
        XCTAssertGreaterThanOrEqual(app.staticTexts.matching(identifier: "1 个账户").count, 2,
                                    "Both contacts must retain their actual linked-account count.")
        assertPrivateIdentifiersHidden(app)
        snapshot("atlas-masked-unlabelled-overview", app: app)
    }

    @MainActor func testMaskedAssetDetailsAndAccountMenusHidePrivateIdentifiers() {
        let app = launch(assets: true)
        app.atlasSelectTab("搜索")
        let search = app.textFields["atlas.search.field"].firstMatch
        tap(search)
        search.atlasReplaceText(with: "Privacy")
        search.typeText("\n")

        let fixtures = [
            (name: "Privacy Server", id: "10000000-0000-4000-8000-000000000006", editor: "编辑服务器"),
            (name: "Privacy Subscription", id: "10000000-0000-4000-8000-000000000007", editor: "编辑订阅")
        ]
        for (index, asset) in fixtures.enumerated() {
            let result = app.buttons["atlas.search.assetResult." + asset.id].firstMatch
            reach(result, in: app)
            XCTAssertTrue(result.label.contains(asset.name))
            tap(result)
            let detailNavigation = app.navigationBars[asset.name].firstMatch
            XCTAssertTrue(detailNavigation.waitForExistence(timeout: 10))
            let detailScrolls = app.scrollViews.matching(identifier: "atlas.asset.detailScroll")
            let detailScroll = detailScrolls.firstMatch
            XCTAssertTrue(detailScroll.waitForExistence(timeout: 10))
            XCTAssertEqual(detailScrolls.count, 1, "The asset detail must expose one actual scroll container.")
            let detailWindow = app.windows.containing(.scrollView, identifier: "atlas.asset.detailScroll").firstMatch

            let accountLink = detailScroll.buttons["atlas.asset.accountLink"].firstMatch
            app.atlasReach(accountLink, in: detailScroll, window: detailWindow, navigationBar: detailNavigation)
            XCTAssertTrue(accountLink.label.contains(maskedUsername), "The detail account row must display the masked username.")
            assertPrivateIdentifiersHidden(app)
            if index == 0 { snapshot("atlas-masked-asset-detail", app: app) }
            if index == 1 {
                let paymentValues = detailScroll.staticTexts.matching(identifier: "atlas.asset.paymentCard")
                let paymentCard = paymentValues.firstMatch
                // This is a selectable value, not a button. Require its entire real frame in the
                // current detail viewport instead of interpreting hit-testability as visibility.
                app.atlasReach(paymentCard, in: detailScroll, window: detailWindow,
                               navigationBar: detailNavigation, requiresHittable: false)
                XCTAssertEqual(paymentValues.count, 1, "The current detail must have one payment-card value.")
                XCTAssertEqual(paymentCard.label, "Privacy Card")
                assertPrivateIdentifiersHidden(app)
                snapshot("atlas-masked-subscription-payment-card", app: app)
            }

            let edit = detailScroll.buttons["atlas.detail.edit"].firstMatch
            app.atlasReach(edit, in: detailScroll, window: detailWindow, navigationBar: detailNavigation)
            tap(edit)
            XCTAssertTrue(app.navigationBars[asset.editor].firstMatch.waitForExistence(timeout: 10))
            let editorScroll = app.scrollViews["atlas.editor.scroll"].firstMatch
            let editorWindow = app.windows.containing(.scrollView, identifier: "atlas.editor.scroll").firstMatch
            let editorNavigation = app.navigationBars.containing(.button, identifier: "atlas.editor.save").firstMatch
            let accountMenu = editorScroll.buttons["账户"].firstMatch
            app.atlasReach(accountMenu, in: editorScroll, window: editorWindow, navigationBar: editorNavigation,
                           bottomBar: app.buttons["atlas.editor.saveContinue"].firstMatch)
            XCTAssertEqual(accountMenu.value as? String, maskedUsername,
                           "The selected account in the editor must expose only its masked value.")
            assertPrivateIdentifiersHidden(app)
            tap(accountMenu)

            // Require the real menu and its actual choice, not merely an unchanged page below it.
            let unlinked = app.buttons["不关联"].firstMatch
            let accountChoice = app.buttons[maskedUsername].firstMatch
            XCTAssertTrue(unlinked.waitForExistence(timeout: 8))
            XCTAssertTrue(accountChoice.waitForExistence(timeout: 8))
            XCTAssertTrue(unlinked.isHittable)
            XCTAssertTrue(accountChoice.isHittable)
            XCTAssertEqual(accountChoice.label, maskedUsername)
            assertPrivateIdentifiersHidden(app)
            if index == 1 { snapshot("atlas-masked-asset-account-menu", app: app) }
            tap(accountChoice)
            let menuClosed = XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == false"), object: unlinked)
            XCTAssertEqual(XCTWaiter.wait(for: [menuClosed], timeout: 8), .completed)
            XCTAssertEqual(accountMenu.value as? String, maskedUsername)

            // Selecting the same existing account must preserve the relation and leave no draft changes.
            tap(app.buttons["atlas.editor.cancel"].firstMatch)
            let editorClosed = XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == false"),
                                                        object: app.buttons["atlas.editor.save"].firstMatch)
            XCTAssertEqual(XCTWaiter.wait(for: [editorClosed], timeout: 8), .completed)
            XCTAssertFalse(app.buttons["atlas.editor.discard"].firstMatch.exists)
            XCTAssertTrue(app.navigationBars[asset.name].firstMatch.waitForExistence(timeout: 8))
            app.atlasReach(accountLink, in: detailScroll, window: detailWindow,
                           navigationBar: detailNavigation, towardsTop: true)
            XCTAssertTrue(accountLink.label.contains(maskedUsername), "Cancelling must retain the actual masked account link in the detail.")
            assertPrivateIdentifiersHidden(app)
            tap(app.navigationBars[asset.name].buttons["完成"].firstMatch)
            XCTAssertTrue(search.waitForExistence(timeout: 10))
            XCTAssertTrue(result.waitForExistence(timeout: 8), "Cancelling an unchanged editor must retain the same asset UUID.")
        }
    }
}
