import XCTest

/// Progressive capture regressions using only an isolated, synthetic, disk-backed UI session.
final class AtlasProgressiveInteractionTests: XCTestCase {
    private let session = UUID().uuidString

    override func setUpWithError() throws { continueAfterFailure = false }

    @MainActor private func launch(masked: Bool = false, identities: Int = 0) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = [
            "--atlas-ui-test", "--atlas-test-session", session, "--atlas-test-reset",
            "-atlas.onboarded", "YES", "-atlas.requireUnlock", "NO",
            "-atlas.mask", masked ? "YES" : "NO"
        ]
        if identities > 0 { app.launchArguments += ["--atlas-test-seed-identities", String(identities)] }
        app.launch()
        XCTAssertTrue(app.buttons["atlas.add"].firstMatch.waitForExistence(timeout: 15))
        return app
    }

    @MainActor private func relaunch(_ app: XCUIApplication, masked: Bool? = nil) {
        app.terminate()
        app.launchArguments.removeAll { $0 == "--atlas-test-reset" }
        if let masked, let index = app.launchArguments.firstIndex(of: "-atlas.mask") {
            app.launchArguments[index + 1] = masked ? "YES" : "NO"
        }
        app.launch()
        XCTAssertTrue(app.buttons["atlas.add"].firstMatch.waitForExistence(timeout: 15))
    }

    @MainActor private func reach(_ element: XCUIElement, in app: XCUIApplication, towardsTop: Bool = false) {
        for _ in 0..<8 {
            if element.exists && element.isHittable { break }
            let start = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: towardsTop ? 0.35 : 0.70))
            let end = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: towardsTop ? 0.60 : 0.45))
            start.press(forDuration: 0.05, thenDragTo: end)
        }
        XCTAssertTrue(element.exists || element.waitForExistence(timeout: 8), "Missing control: \(element.identifier)")
        XCTAssertTrue(element.isHittable, "Unreachable control: \(element.identifier)")
    }

    @MainActor private func tap(_ element: XCUIElement, in app: XCUIApplication, scroll: Bool = false, towardsTop: Bool = false) {
        if scroll { reach(element, in: app, towardsTop: towardsTop) }
        else { XCTAssertTrue(element.exists || element.waitForExistence(timeout: 10)) }
        if !element.isHittable {
            let ready = XCTNSPredicateExpectation(predicate: NSPredicate(format: "hittable == true"), object: element)
            XCTAssertEqual(XCTWaiter.wait(for: [ready], timeout: 8), .completed, "Unreachable control: \(element.identifier)")
        }
        element.tap()
    }

    @MainActor private func fill(_ element: XCUIElement, _ value: String, in app: XCUIApplication, towardsTop: Bool = false) {
        tap(element, in: app, scroll: true, towardsTop: towardsTop)
        if element.elementType == .textView {
            XCTAssertEqual(element.value as? String, "", "These scenarios fill a new note and must not append to an existing note.")
            element.typeText(value)
            XCTAssertEqual(element.value as? String, value)
        } else {
            let submits = value.hasSuffix("\n")
            let entered = submits ? String(value.dropLast()) : value
            element.atlasReplaceText(with: entered)
            if submits { element.typeText("\n") }
        }
    }

    @MainActor private func fill(_ identifier: String, _ value: String, in app: XCUIApplication, towardsTop: Bool = false) {
        fill(app.textFields[identifier].firstMatch, value, in: app, towardsTop: towardsTop)
    }

    @MainActor private func begin(_ kind: String, in app: XCUIApplication) {
        tap(app.buttons["atlas.add"].firstMatch, in: app)
        tap(app.buttons["atlas.new." + kind].firstMatch, in: app, scroll: true)
        XCTAssertTrue(app.buttons["atlas.editor.save"].firstMatch.waitForExistence(timeout: 10))
    }

    @MainActor private func waitForEditorToClose(_ app: XCUIApplication) {
        let gone = XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == false"), object: app.buttons["atlas.editor.save"].firstMatch)
        XCTAssertEqual(XCTWaiter.wait(for: [gone], timeout: 10), .completed)
    }

    @MainActor private func save(_ app: XCUIApplication) {
        let button = app.buttons["atlas.editor.save"].firstMatch
        XCTAssertTrue(button.isEnabled)
        tap(button, in: app)
        waitForEditorToClose(app)
    }

    @MainActor private func discardEditor(_ app: XCUIApplication) {
        tap(app.buttons["atlas.editor.cancel"].firstMatch, in: app)
        tap(app.buttons["atlas.editor.discard"].firstMatch, in: app)
        waitForEditorToClose(app)
    }

    @MainActor private func cancelDuplicatePrompt(_ app: XCUIApplication) {
        let popover = app.popovers.firstMatch
        let keep = app.buttons["atlas.account.duplicate.keep"].firstMatch
        XCTAssertTrue(popover.waitForExistence(timeout: 8))
        XCTAssertTrue(keep.waitForExistence(timeout: 8))
        let dismissRegion = app.otherElements["PopoverDismissRegion"].firstMatch
        XCTAssertTrue(dismissRegion.waitForExistence(timeout: 8))
        XCTAssertTrue(dismissRegion.isHittable)

        // iOS presents this confirmation as a popover and omits its cancel-role button.
        // Use the native dismissal region, at a visible point outside the actual popover.
        let visibleRegion = dismissRegion.frame.intersection(app.frame)
        let candidates = [
            CGPoint(x: visibleRegion.minX + visibleRegion.width * 0.1, y: visibleRegion.midY),
            CGPoint(x: visibleRegion.maxX - visibleRegion.width * 0.1, y: visibleRegion.midY),
            CGPoint(x: visibleRegion.midX, y: visibleRegion.maxY - visibleRegion.height * 0.1)
        ]
        guard let point = candidates.first(where: {
            visibleRegion.contains($0) && !popover.frame.insetBy(dx: -8, dy: -8).contains($0)
        }) else {
            XCTFail("The duplicate confirmation has no visible native dismissal point.")
            return
        }
        dismissRegion.coordinate(withNormalizedOffset: .zero)
            .withOffset(CGVector(dx: point.x - dismissRegion.frame.minX, dy: point.y - dismissRegion.frame.minY)).tap()
        let gone = XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == false"), object: popover)
        XCTAssertEqual(XCTWaiter.wait(for: [gone], timeout: 8), .completed)
        XCTAssertFalse(keep.exists)
        XCTAssertTrue(app.buttons["atlas.editor.save"].firstMatch.exists)
    }

    @MainActor private func closeTypePicker(_ app: XCUIApplication) {
        tap(app.buttons["atlas.add.cancel"].firstMatch, in: app)
        XCTAssertTrue(app.buttons["atlas.add"].firstMatch.waitForExistence(timeout: 10))
    }

    @MainActor private func closeDetail(_ app: XCUIApplication) {
        tap(app.buttons["完成"].firstMatch, in: app)
        XCTAssertTrue(app.buttons["atlas.add"].firstMatch.waitForExistence(timeout: 10))
    }

    @MainActor private func search(_ text: String, in app: XCUIApplication) {
        app.atlasSelectTab("搜索")
        fill("atlas.search.field", text + "\n", in: app, towardsTop: true)
    }

    @MainActor private func results(_ kind: String, in app: XCUIApplication) -> XCUIElementQuery {
        app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "atlas.search." + kind + "Result."))
    }

    @MainActor private func snapshot(_ name: String, app: XCUIApplication) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    @MainActor private func editAccount(_ platform: String, in app: XCUIApplication) {
        search(platform, in: app)
        tap(results("account", in: app).firstMatch, in: app, scroll: true)
        tap(app.buttons["atlas.detail.edit"].firstMatch, in: app, scroll: true)
    }

    @MainActor private func joinPhone(_ value: String, in app: XCUIApplication) {
        tap(app.buttons["atlas.account.addIdentity"].firstMatch, in: app, scroll: true)
        tap(app.segmentedControls["atlas.inlineIdentity.kind"].buttons["手机号"].firstMatch, in: app)
        fill("atlas.inlineIdentity.value", value, in: app)
        tap(app.buttons["atlas.inlineIdentity.confirm"].firstMatch, in: app)
        XCTAssertTrue(app.buttons["atlas.editor.save"].firstMatch.waitForExistence(timeout: 8))
    }

    @MainActor func testNoteClassificationPreservesRecordAndLongNotesAfterRelaunch() {
        let app = launch()
        let note = (1...8).map { "Line \($0): Keep the original detail for later." }.joined(separator: "\n") + "\nEND OF SAVED NOTE"
        begin("note", in: app)
        fill("atlas.asset.name", "Progressive Domain Record", in: app)
        fill(app.textViews["atlas.notes.editor"].firstMatch, note, in: app)
        save(app)
        search("Progressive Domain Record", in: app)
        let identifier = results("asset", in: app).firstMatch.identifier
        XCTAssertFalse(identifier.isEmpty)
        relaunch(app)
        search("Progressive Domain Record", in: app)
        XCTAssertEqual(results("asset", in: app).firstMatch.identifier, identifier)
        tap(results("asset", in: app).firstMatch, in: app)
        let notes = app.staticTexts["atlas.notes.content"].firstMatch
        reach(notes, in: app)
        XCTAssertEqual(notes.label, note)
        snapshot("atlas-progressive-long-notes", app: app)
        tap(app.buttons["atlas.detail.edit"].firstMatch, in: app, scroll: true)
        tap(app.buttons["atlas.asset.kind"].firstMatch, in: app)
        tap(app.buttons["域名"].firstMatch, in: app)
        save(app)
        XCTAssertFalse(app.staticTexts["稍后整理，可在编辑中补充类型"].exists)
        closeDetail(app)
        relaunch(app)
        search("Progressive Domain Record", in: app)
        XCTAssertEqual(results("asset", in: app).firstMatch.identifier, identifier)
        tap(results("asset", in: app).firstMatch, in: app)
        tap(app.buttons["atlas.detail.edit"].firstMatch, in: app, scroll: true)
        XCTAssertTrue(app.navigationBars["编辑域名"].firstMatch.waitForExistence(timeout: 8))
        XCTAssertFalse(app.buttons["atlas.asset.kind"].firstMatch.exists)
        tap(app.buttons["atlas.editor.cancel"].firstMatch, in: app)
        reach(notes, in: app)
        XCTAssertEqual(notes.label, note)
        snapshot("atlas-classified-note-relaunch", app: app)
    }

    @MainActor func testInlinePhoneDiscardLeavesNoRecordThenSavePersists() {
        let app = launch()
        begin("account", in: app)
        fill("atlas.account.platformName", "Phone Later Service", in: app)
        save(app)
        editAccount("Phone Later Service", in: app)
        joinPhone("13800138000", in: app)
        discardEditor(app)
        closeDetail(app)
        relaunch(app)
        search("13800138000", in: app)
        XCTAssertEqual(results("identity", in: app).count, 0)
        XCTAssertEqual(results("account", in: app).count, 0)
        editAccount("Phone Later Service", in: app)
        joinPhone("13800138000", in: app)
        save(app)
        closeDetail(app)
        relaunch(app)
        search("13800138000", in: app)
        XCTAssertTrue(results("identity", in: app).firstMatch.waitForExistence(timeout: 8))
        XCTAssertEqual(results("identity", in: app).count, 1)
        XCTAssertEqual(results("account", in: app).count, 1)
        tap(results("account", in: app).firstMatch, in: app)
        XCTAssertTrue(app.staticTexts["+86 138 0013 8000"].firstMatch.waitForExistence(timeout: 8))
        snapshot("atlas-inline-phone-relaunch", app: app)
    }

    @MainActor func testDuplicateAccountCancelAndExplicitKeepNeverMerge() {
        let app = launch()
        func fillAccount() {
            fill("atlas.account.platformName", "Duplicate Service", in: app)
            fill("atlas.account.username", "same-user", in: app)
        }
        begin("account", in: app); fillAccount(); save(app)
        begin("account", in: app); fillAccount()
        tap(app.buttons["atlas.editor.save"].firstMatch, in: app)
        cancelDuplicatePrompt(app)
        XCTAssertEqual(app.textFields["atlas.account.username"].firstMatch.value as? String, "same-user")
        discardEditor(app); closeTypePicker(app)
        search("Duplicate Service", in: app)
        XCTAssertEqual(results("account", in: app).count, 1)
        let originalID = results("account", in: app).firstMatch.identifier
        begin("account", in: app); fillAccount()
        tap(app.buttons["atlas.editor.save"].firstMatch, in: app)
        tap(app.buttons["atlas.account.duplicate.keep"].firstMatch, in: app)
        waitForEditorToClose(app)
        search("Duplicate Service", in: app)
        XCTAssertEqual(results("account", in: app).count, 2)
        let savedIDs = Set(results("account", in: app).allElementsBoundByIndex.map(\.identifier))
        XCTAssertEqual(savedIDs.count, 2)
        XCTAssertTrue(savedIDs.contains(originalID))
        relaunch(app)
        search("Duplicate Service", in: app)
        XCTAssertEqual(Set(results("account", in: app).allElementsBoundByIndex.map(\.identifier)), savedIDs)
        snapshot("atlas-duplicate-accounts-kept", app: app)
    }

    @MainActor func testIdentityEditReturnsToUpdatedDetailAndCancelPreservesSavedValue() {
        let app = launch()
        begin("email", in: app)
        fill("atlas.identity.value", "before-edit@example.com", in: app)
        save(app)
        search("before-edit@example.com", in: app)
        let identifier = results("identity", in: app).firstMatch.identifier
        tap(results("identity", in: app).firstMatch, in: app)
        tap(app.buttons["atlas.detail.edit"].firstMatch, in: app, scroll: true)
        fill("atlas.identity.value", "after-edit@example.com", in: app)
        save(app)
        let updatedValue = app.staticTexts["after-edit@example.com"].firstMatch
        reach(updatedValue, in: app, towardsTop: true)
        tap(app.buttons["atlas.detail.edit"].firstMatch, in: app, scroll: true)
        fill("atlas.identity.value", "discard-edit@example.com", in: app)
        discardEditor(app)
        closeDetail(app)
        relaunch(app)
        search("discard-edit@example.com", in: app)
        XCTAssertEqual(results("identity", in: app).count, 0)
        search("before-edit@example.com", in: app)
        XCTAssertEqual(results("identity", in: app).count, 0)
        search("after-edit@example.com", in: app)
        XCTAssertEqual(results("identity", in: app).firstMatch.identifier, identifier)
        snapshot("atlas-identity-edit-relaunch", app: app)
    }

    @MainActor func testPlatformManualColorSurvivesNoteEditAndRelaunch() {
        let app = launch()
        begin("platform", in: app)
        fill("atlas.platform.name", "GitHub", in: app)
        tap(app.buttons["atlas.editor.more"].firstMatch, in: app, scroll: true)
        tap(app.buttons["atlas.platform.color.sunset"].firstMatch, in: app, scroll: true)
        fill("atlas.platform.domain", "github.com", in: app, towardsTop: true)
        let color = app.descendants(matching: .any).matching(identifier: "atlas.platform.color").firstMatch
        reach(color, in: app)
        XCTAssertEqual(color.value as? String, "#FF9F0A")
        save(app)
        search("GitHub", in: app)
        let identifier = results("platform", in: app).firstMatch.identifier
        tap(results("platform", in: app).firstMatch, in: app)
        let savedColor = app.descendants(matching: .any).matching(identifier: "atlas.platform.savedColor").firstMatch
        XCTAssertEqual(savedColor.value as? String, "#FF9F0A")
        tap(app.buttons["atlas.detail.edit"].firstMatch, in: app, scroll: true)
        fill(app.textViews["atlas.notes.editor"].firstMatch, "Keep my chosen platform color.", in: app)
        save(app)
        reach(savedColor, in: app, towardsTop: true)
        XCTAssertEqual(savedColor.value as? String, "#FF9F0A")
        closeDetail(app)
        relaunch(app)
        search("GitHub", in: app)
        XCTAssertEqual(results("platform", in: app).firstMatch.identifier, identifier)
        tap(results("platform", in: app).firstMatch, in: app)
        XCTAssertEqual(savedColor.value as? String, "#FF9F0A")
        let notes = app.staticTexts["atlas.notes.content"].firstMatch
        reach(notes, in: app)
        XCTAssertEqual(notes.label, "Keep my chosen platform color.")
        snapshot("atlas-platform-color-preserved", app: app)
    }

    @MainActor func testMaskedSearchAndRelationshipLabelsHidePrivateIdentifiers() {
        let app = launch()
        let email = "privacy.contact@example.com"
        let username = "private-user-key"
        begin("email", in: app)
        fill("atlas.identity.value", email, in: app)
        save(app)
        begin("account", in: app)
        fill("atlas.account.platformName", "Privacy Service", in: app)
        fill("atlas.account.username", username, in: app)
        tap(app.buttons["atlas.editor.more"].firstMatch, in: app, scroll: true)
        let identityLink = app.switches["关联 Example 邮箱"].firstMatch
        reach(identityLink, in: app)
        XCTAssertEqual(identityLink.value as? String, "0")
        // SwiftUI exposes this switch with the full label row's AX bounds. The recorded
        // center tap hit its text; activate the visible native slider on the right instead.
        identityLink.coordinate(withNormalizedOffset: CGVector(dx: 0.90, dy: 0.5)).tap()
        let linked = XCTNSPredicateExpectation(predicate: NSPredicate(format: "value == %@", "1"), object: identityLink)
        XCTAssertEqual(XCTWaiter.wait(for: [linked], timeout: 8), .completed)
        XCTAssertEqual(identityLink.value as? String, "1")
        save(app)
        search("privacy", in: app)
        reach(results("identity", in: app).firstMatch, in: app)
        XCTAssertTrue(results("identity", in: app).firstMatch.label.contains(email))
        XCTAssertTrue(results("account", in: app).firstMatch.label.contains(username))
        relaunch(app, masked: true)
        search("privacy", in: app)
        reach(results("identity", in: app).firstMatch, in: app)
        XCTAssertTrue(results("identity", in: app).firstMatch.label.contains("pr•••@e•••"))
        XCTAssertTrue(results("account", in: app).firstMatch.label.contains("p••••••"))
        for secret in [email, username] {
            XCTAssertFalse(app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", secret)).firstMatch.exists)
            XCTAssertFalse(app.buttons.matching(NSPredicate(format: "label CONTAINS %@", secret)).firstMatch.exists)
        }
        snapshot("atlas-masked-search", app: app)
        app.atlasSelectTab("关系")
        XCTAssertTrue(app.buttons["atlas.graph.choose"].firstMatch.waitForExistence(timeout: 8))
        XCTAssertTrue(app.buttons["账户，p••••••"].firstMatch.waitForExistence(timeout: 8))
        for secret in [email, username] {
            XCTAssertFalse(app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", secret)).firstMatch.exists)
            XCTAssertFalse(app.buttons.matching(NSPredicate(format: "label CONTAINS %@", secret)).firstMatch.exists)
        }
        snapshot("atlas-masked-relationships", app: app)
    }

    @MainActor func testSixtyContactsRemainSelectableWithoutOverflow() {
        let app = launch(identities: 60)
        tap(app.buttons["atlas.identities.find"].firstMatch, in: app)
        let searchField = app.searchFields.firstMatch
        fill(searchField, "Seed Contact 060\n", in: app)
        let choice = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "atlas.identities.choice.")).firstMatch
        XCTAssertTrue(choice.waitForExistence(timeout: 8))
        XCTAssertTrue(choice.label.contains("Seed Contact 060"))
        let selectedID = String(choice.identifier.dropFirst("atlas.identities.choice.".count))
        tap(choice, in: app)
        let card = app.buttons["atlas.wallet.identity." + selectedID].firstMatch
        reach(card, in: app)
        XCTAssertEqual(card.value as? String, "当前卡片")
        let position = app.descendants(matching: .any).matching(identifier: "atlas.wallet.position").firstMatch
        reach(position, in: app)
        XCTAssertEqual(position.value as? String, "60 / 60")
        XCTAssertGreaterThanOrEqual(position.frame.minX, app.frame.minX)
        XCTAssertLessThanOrEqual(position.frame.maxX, app.frame.maxX)
        snapshot("atlas-sixty-contact-wallet", app: app)
        let cardFrame = card.frame
        XCTAssertGreaterThan(cardFrame.width, 0)
        XCTAssertGreaterThan(cardFrame.height, 0)
        XCTAssertGreaterThanOrEqual(cardFrame.minX, app.frame.minX)
        XCTAssertLessThanOrEqual(cardFrame.maxX, app.frame.maxX)
        XCTAssertGreaterThanOrEqual(cardFrame.minY, app.frame.minY)
        XCTAssertLessThanOrEqual(cardFrame.maxY, app.frame.maxY)
        tap(card, in: app)
        XCTAssertTrue(app.navigationBars["Seed Contact 060"].firstMatch.waitForExistence(timeout: 10))
        XCTAssertTrue(app.staticTexts["seed060@example.com"].firstMatch.waitForExistence(timeout: 8))
        closeDetail(app)
        relaunch(app)
        tap(app.buttons["atlas.identities.find"].firstMatch, in: app)
        fill(app.searchFields.firstMatch, "seed060@example.com\n", in: app)
        XCTAssertTrue(app.buttons["atlas.identities.choice." + selectedID].firstMatch.waitForExistence(timeout: 8))
    }
}
