import XCTest

extension XCUIApplication {
    /// Expand the system's collapsed tab bar through its visible selected button before switching tabs.
    @MainActor
    func atlasSelectTab(_ title: String, file: StaticString = #filePath, line: UInt = #line) {
        let bar = tabBars.firstMatch
        guard bar.waitForExistence(timeout: 10) else {
            XCTFail("The tab bar is not present when selecting \(title).", file: file, line: line)
            return
        }

        if bar.buttons.count == 1 {
            let collapsed = bar.buttons.firstMatch
            guard collapsed.isSelected else {
                XCTFail("The only tab button is not the selected collapsed tab.", file: file, line: line)
                return
            }
            let otherTitle = collapsed.label == "卡包" ? "记录" : "卡包"
            let expandable = XCTNSPredicateExpectation(predicate: NSPredicate(format: "hittable == true"), object: collapsed)
            guard XCTWaiter.wait(for: [expandable], timeout: 8) == .completed else {
                XCTFail("The collapsed tab cannot be tapped.", file: file, line: line)
                return
            }
            collapsed.tap()
            // A different tab must become exposed; tapping the selected tab alone does not prove expansion.
            guard bar.buttons[otherTitle].firstMatch.waitForExistence(timeout: 8) else {
                XCTFail("Tapping the collapsed tab did not expose the other tabs.", file: file, line: line)
                return
            }
        }

        let target = bar.buttons[title].firstMatch
        guard target.waitForExistence(timeout: 10) else {
            XCTFail("The requested tab is missing: \(title).", file: file, line: line)
            return
        }
        let reachable = XCTNSPredicateExpectation(predicate: NSPredicate(format: "hittable == true"), object: target)
        guard XCTWaiter.wait(for: [reachable], timeout: 8) == .completed else {
            XCTFail("The requested tab cannot be tapped: \(title).", file: file, line: line)
            return
        }
        target.tap()
        let selected = XCTNSPredicateExpectation(predicate: NSPredicate(format: "selected == true"), object: bar.buttons[title].firstMatch)
        XCTAssertEqual(XCTWaiter.wait(for: [selected], timeout: 8), .completed,
                       "The requested tab did not become selected: \(title).", file: file, line: line)
    }
}

extension XCUIElement {
    /// Replace a single-line field through real text selection, independent of caret placement.
    /// iOS selects the paragraph on a triple tap; both empty and final values are asserted.
    @MainActor
    func atlasReplaceText(with text: String, file: StaticString = #filePath, line: UInt = #line) {
        let previous = value as? String ?? ""
        if !previous.isEmpty && previous != placeholderValue {
            tap(withNumberOfTaps: 3, numberOfTouches: 1)
            typeText(XCUIKeyboardKey.delete.rawValue)
            let remaining = value as? String ?? ""
            XCTAssertTrue(remaining.isEmpty || remaining == placeholderValue,
                          "The field was not fully cleared: \(identifier)", file: file, line: line)
        }
        if !text.isEmpty { typeText(text) }
        let actual = value as? String ?? ""
        if text.isEmpty {
            XCTAssertTrue(actual.isEmpty || actual == placeholderValue, file: file, line: line)
        } else {
            XCTAssertEqual(actual, text, "Typed text differs from the intended value: \(identifier)", file: file, line: line)
        }
    }
}
