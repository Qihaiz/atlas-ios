import XCTest

/// Local suggestions are exercised through the ordinary editor in an isolated, disk-backed session.
final class AtlasSuggestionInteractionTests: XCTestCase {
    private let session = UUID().uuidString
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
            XCTFail("The suggestion scenario has no active editor or named asset detail.")
            return nil
        }
        return (app.scrollViews["atlas.asset.detailScroll"].firstMatch,
                app.windows.containing(.scrollView, identifier: "atlas.asset.detailScroll").firstMatch,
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

    @MainActor private func tap(_ element: XCUIElement, in app: XCUIApplication, scroll: Bool = false, towardsTop: Bool = false) {
        if scroll {
            reach(element, in: app, towardsTop: towardsTop)
        } else if !element.exists || !element.isHittable {
            let ready = XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == true AND hittable == true"), object: element)
            XCTAssertEqual(XCTWaiter.wait(for: [ready], timeout: 10), .completed,
                           "Control must exist and be reachable.")
        }
        element.tap()
    }

    @MainActor private func waitUntilGone(_ element: XCUIElement) {
        if !element.exists { return }
        let gone = XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == false"), object: element)
        XCTAssertEqual(XCTWaiter.wait(for: [gone], timeout: 8), .completed)
    }

    @MainActor private func dismissKeyboard(_ app: XCUIApplication) {
        if app.keyboards.firstMatch.exists {
            let dismiss = app.toolbars.buttons["收起键盘"].firstMatch
            tap(dismiss.exists ? dismiss : app.buttons["收起键盘"].firstMatch, in: app)
            waitUntilGone(app.keyboards.firstMatch)
        }
    }

    @MainActor private func beginNote(_ app: XCUIApplication) {
        tap(app.buttons["atlas.add"].firstMatch, in: app)
        tap(app.buttons["atlas.new.note"].firstMatch, in: app)
        XCTAssertTrue(app.navigationBars["新建随手记"].firstMatch.waitForExistence(timeout: 8))
    }

    @MainActor private func fillName(_ name: String, in app: XCUIApplication) {
        let field = app.textFields["atlas.asset.name"].firstMatch
        guard focus(field, in: app, towardsTop: true) else { return }
        field.atlasReplaceText(with: name)
        dismissKeyboard(app)
    }

    @MainActor private func assertEditorKind(_ kind: String, isNew: Bool, in app: XCUIApplication) {
        let title = (isNew ? "新建" : "编辑") + kind
        XCTAssertTrue(app.navigationBars[title].firstMatch.waitForExistence(timeout: 8))
        XCTAssertEqual(app.buttons["atlas.asset.kind"].firstMatch.value as? String, kind)
    }

    @MainActor private func assertNoteSuggestion(_ kind: String, in app: XCUIApplication) {
        let suggestion = app.buttons["atlas.asset.kindSuggestion"].firstMatch
        reach(suggestion, in: app, towardsTop: true)
        XCTAssertEqual(suggestion.value as? String, kind)
        XCTAssertEqual(app.buttons["atlas.asset.kind"].firstMatch.value as? String, "随手记",
                       "A visible suggestion must not change the draft without acceptance.")
    }

    @MainActor private func acceptSuggestion(_ kind: String, isNew: Bool, in app: XCUIApplication) {
        tap(app.buttons["atlas.asset.kindSuggestion"].firstMatch, in: app)
        assertEditorKind(kind, isNew: isNew, in: app)
        XCTAssertFalse(app.buttons["atlas.asset.kindSuggestion"].firstMatch.exists,
                       "An explicitly selected type must not continue receiving classification suggestions.")
    }

    @MainActor private func changeBackToNote(isNew: Bool, in app: XCUIApplication) {
        tap(app.buttons["atlas.asset.kind"].firstMatch, in: app, scroll: true, towardsTop: true)
        tap(app.buttons["随手记"].firstMatch, in: app)
        assertEditorKind("随手记", isNew: isNew, in: app)
    }

    @MainActor private func save(_ app: XCUIApplication) {
        let save = app.buttons["atlas.editor.save"].firstMatch
        XCTAssertTrue(save.isEnabled)
        tap(save, in: app)
        waitUntilGone(save)
    }

    @MainActor private func search(_ text: String, in app: XCUIApplication) {
        app.atlasSelectTab("搜索")
        let field = app.textFields["atlas.search.field"].firstMatch
        guard focus(field, in: app, search: true, towardsTop: true) else { return }
        field.atlasReplaceText(with: text)
        field.typeText("\n")
        waitUntilGone(app.keyboards.firstMatch)
    }

    @MainActor private func assetResults(in app: XCUIApplication) -> XCUIElementQuery {
        app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "atlas.search.assetResult."))
    }

    @MainActor private func snapshot(_ name: String, app: XCUIApplication) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    @MainActor func testDomainSuggestionCanBeIgnoredRevertedAndSavedAfterRelaunch() {
        let app = launch()
        let name = "suggestion.example.com"
        let note = "Keep this note.\nEND OF SUGGESTION NOTE"
        beginNote(app)
        fillName(name, in: app)
        let noteEditor = app.textViews["atlas.notes.editor"].firstMatch
        guard focus(noteEditor, in: app) else { return }
        XCTAssertEqual(noteEditor.value as? String, "")
        noteEditor.typeText(note)
        XCTAssertEqual(noteEditor.value as? String, note)
        dismissKeyboard(app)

        assertNoteSuggestion("域名", in: app)
        assertEditorKind("随手记", isNew: true, in: app)
        snapshot("atlas-suggestion-unaccepted-note", app: app)
        // Ignoring a suggestion must still allow an ordinary, unclassified save.
        save(app)
        search(name, in: app)
        let results = assetResults(in: app)
        XCTAssertTrue(results.firstMatch.waitForExistence(timeout: 8))
        XCTAssertEqual(results.count, 1)
        let savedIdentifier = results.firstMatch.identifier
        XCTAssertFalse(savedIdentifier.isEmpty)
        tap(results.firstMatch, in: app)
        XCTAssertTrue(app.navigationBars[name].firstMatch.waitForExistence(timeout: 8))
        detailTitle = name
        XCTAssertTrue(app.staticTexts["稍后整理，可在编辑中补充类型"].firstMatch.waitForExistence(timeout: 8),
                      "Ignoring the suggestion must save a note, not a domain.")
        let savedNote = app.staticTexts["atlas.notes.content"].firstMatch
        reach(savedNote, in: app, requiresHittable: false)
        XCTAssertEqual(savedNote.label, note)

        tap(app.buttons["atlas.detail.edit"].firstMatch, in: app, scroll: true)
        assertEditorKind("随手记", isNew: false, in: app)
        assertNoteSuggestion("域名", in: app)
        acceptSuggestion("域名", isNew: false, in: app)
        changeBackToNote(isNew: false, in: app)
        XCTAssertEqual(app.textFields["atlas.asset.name"].firstMatch.value as? String, name)
        reach(noteEditor, in: app)
        XCTAssertEqual(noteEditor.value as? String, note,
                       "Accepting and reverting a suggestion must retain the complete note.")
        assertNoteSuggestion("域名", in: app)
        acceptSuggestion("域名", isNew: false, in: app)
        save(app)

        relaunch(app)
        search(name, in: app)
        XCTAssertTrue(results.firstMatch.waitForExistence(timeout: 8))
        XCTAssertEqual(results.count, 1, "Classification must update the existing record, not create another one.")
        XCTAssertEqual(results.firstMatch.identifier, savedIdentifier)
        tap(results.firstMatch, in: app)
        XCTAssertTrue(app.navigationBars[name].firstMatch.waitForExistence(timeout: 8))
        XCTAssertFalse(app.staticTexts["稍后整理，可在编辑中补充类型"].exists)
        tap(app.buttons["atlas.detail.edit"].firstMatch, in: app, scroll: true)
        XCTAssertTrue(app.navigationBars["编辑域名"].firstMatch.waitForExistence(timeout: 8),
                      "The accepted type must persist across a real process restart.")
        XCTAssertFalse(app.buttons["atlas.asset.kind"].firstMatch.exists)
        XCTAssertFalse(app.buttons["atlas.asset.kindSuggestion"].firstMatch.exists)
        tap(app.buttons["atlas.editor.cancel"].firstMatch, in: app)
        waitUntilGone(app.buttons["atlas.editor.save"].firstMatch)
        reach(savedNote, in: app, towardsTop: true, requiresHittable: false)
        XCTAssertEqual(savedNote.label, note)
        snapshot("atlas-suggestion-domain-relaunch", app: app)
    }

    @MainActor func testOtherAssetSuggestionsCanBeRevertedAndDiscardedWithoutRecords() {
        let app = launch()
        let prefix = "Suggestion Draft"
        let cases: [(clue: String, kind: String)] = [
            ("credit card", "卡片"), ("VPS", "服务器"), ("subscription", "订阅")
        ]
        beginNote(app)
        for item in cases {
            let name = prefix + " " + item.clue
            fillName(name, in: app)
            assertNoteSuggestion(item.kind, in: app)
            acceptSuggestion(item.kind, isNew: true, in: app)
            XCTAssertEqual(app.textFields["atlas.asset.name"].firstMatch.value as? String, name)
            changeBackToNote(isNew: true, in: app)
            XCTAssertEqual(app.textFields["atlas.asset.name"].firstMatch.value as? String, name)
            assertNoteSuggestion(item.kind, in: app)
        }

        tap(app.buttons["atlas.editor.cancel"].firstMatch, in: app)
        tap(app.buttons["atlas.editor.discard"].firstMatch, in: app)
        waitUntilGone(app.buttons["atlas.editor.save"].firstMatch)
        // Cancelling an editor returns to the type picker before the entire sheet can close.
        tap(app.buttons["atlas.add.cancel"].firstMatch, in: app)
        XCTAssertTrue(app.buttons["atlas.add"].firstMatch.waitForExistence(timeout: 8))
        relaunch(app)
        search(prefix, in: app)
        XCTAssertTrue(app.staticTexts["没有找到「\(prefix)」"].firstMatch.waitForExistence(timeout: 8))
        XCTAssertEqual(assetResults(in: app).count, 0,
                       "None of the intermediate suggested or reverted drafts may write a record before Save.")
        snapshot("atlas-suggestions-discarded-relaunch", app: app)
    }
}
