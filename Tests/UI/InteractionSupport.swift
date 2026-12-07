import XCTest

extension XCUIApplication {
    /// Reach an element inside an explicitly identified foreground scroll container.
    /// A hittable sliver beneath fixed chrome is not a visible field. Static values may
    /// omit hit-testability, but must satisfy the same complete-frame visibility check.
    @MainActor
    @discardableResult
    func atlasReach(_ element: XCUIElement, in scrollView: XCUIElement, window: XCUIElement,
                    navigationBar: XCUIElement? = nil, bottomBar: XCUIElement? = nil,
                    requiresHittable: Bool = true, towardsTop: Bool = false,
                    file: StaticString = #filePath, line: UInt = #line) -> Bool {
        guard scrollView.waitForExistence(timeout: 8), window.waitForExistence(timeout: 8) else {
            XCTFail("The specified foreground scroll container or its window is missing.", file: file, line: line)
            return false
        }
        if let navigationBar, !navigationBar.waitForExistence(timeout: 8) {
            XCTFail("The specified foreground navigation bar is missing.", file: file, line: line)
            return false
        }
        func valid(_ frame: CGRect) -> Bool {
            !frame.isNull && !frame.isEmpty && frame.minX.isFinite && frame.minY.isFinite
                && frame.width.isFinite && frame.height.isFinite
        }
        func frameIfPresent(_ control: XCUIElement?) -> CGRect? {
            guard let control, control.exists else { return nil }
            let frame = control.frame
            return valid(frame) ? frame : nil
        }

        // Window/navigation geometry remains fixed during a reach. Keyboard-driven changes
        // refresh only the affected scroll/bottom bounds, not the entire accessibility tree.
        let windowFrame = window.frame
        let navigationFrame = navigationBar?.frame
        var scrollFrame = scrollView.frame
        var bottomFrame = frameIfPresent(bottomBar)
        let keyboard = keyboards.firstMatch
        var keyboardVisible = keyboard.exists
        var keyboardFrame: CGRect?
        var keyboardBarFrame: CGRect?
        func refreshKeyboardBounds() {
            keyboardFrame = keyboardVisible ? keyboard.frame : nil
            keyboardBarFrame = nil
            if keyboardVisible {
                let toolbar = toolbars.containing(.button, identifier: "收起键盘").firstMatch
                keyboardBarFrame = frameIfPresent(toolbar) ?? frameIfPresent(buttons["收起键盘"].firstMatch)
            }
        }
        refreshKeyboardBounds()

        func viewport() -> CGRect {
            let base = windowFrame.intersection(scrollFrame)
            guard valid(base) else { return .null }
            var top = base.minY
            var bottom = base.maxY
            if let navigationFrame, navigationFrame.intersects(base) { top = max(top, navigationFrame.maxY) }
            for obstruction in [bottomFrame, keyboardFrame, keyboardBarFrame].compactMap({ $0 }) {
                if obstruction.intersects(base) { bottom = min(bottom, obstruction.minY) }
            }
            // A small interior margin avoids rounded sheet edges and fixed-bar borders.
            guard bottom - top > 16, base.width > 16 else { return .null }
            return CGRect(x: base.minX + 8, y: top + 8, width: base.width - 16, height: bottom - top - 16)
        }

        // Nine observations allow at most eight drags, including a final post-drag check.
        for attempt in 0...8 {
            let visible = viewport()
            guard valid(visible) else {
                XCTFail("The specified scroll container has no unobscured viewport.", file: file, line: line)
                return false
            }
            let targetFrame = element.exists ? element.frame : .null
            if valid(targetFrame), visible.contains(targetFrame) {
                if !requiresHittable || element.isHittable { return true }
                let ready = XCTNSPredicateExpectation(predicate: NSPredicate(format: "hittable == true"), object: element)
                guard XCTWaiter.wait(for: [ready], timeout: 8) == .completed,
                      visible.contains(element.frame) else {
                    XCTFail("The fully visible control cannot be activated: \(element.identifier)", file: file, line: line)
                    return false
                }
                return true
            }
            guard attempt < 8 else {
                XCTFail("Control did not become fully visible after eight drags: \(element.identifier); target \(targetFrame), viewport \(visible)",
                        file: file, line: line)
                return false
            }
            if valid(targetFrame), targetFrame.width > visible.width || targetFrame.height > visible.height {
                XCTFail("The complete control cannot fit in the viewport: \(element.identifier)", file: file, line: line)
                return false
            }

            // Known geometry determines direction. The caller's hint is only for a lazy
            // element that has not yet materialized and therefore has no usable frame.
            let moveTowardsTop = valid(targetFrame) ? targetFrame.minY < visible.minY : towardsTop
            let startY = visible.minY + visible.height * (moveTowardsTop ? 0.25 : 0.75)
            let endY = visible.minY + visible.height * (moveTowardsTop ? 0.75 : 0.25)
            let origin = scrollView.coordinate(withNormalizedOffset: .zero)
            origin.withOffset(CGVector(dx: visible.midX - scrollFrame.minX, dy: startY - scrollFrame.minY))
                .press(forDuration: 0.05,
                       thenDragTo: origin.withOffset(CGVector(dx: visible.midX - scrollFrame.minX, dy: endY - scrollFrame.minY)))
            // Interactive scrolling may dismiss the keyboard. It cannot create one;
            // once absent, no repeated keyboard/chrome queries are needed for this reach.
            if keyboardVisible {
                keyboardVisible = keyboard.exists
                scrollFrame = scrollView.frame
                bottomFrame = frameIfPresent(bottomBar)
                refreshKeyboardBounds()
            }
        }
        return false
    }

    /// Ordinary focus only: no keyboard-focus KVC, forced coordinate activation, or input injection.
    @MainActor
    @discardableResult
    func atlasFocus(_ field: XCUIElement, in scrollView: XCUIElement, window: XCUIElement,
                    navigationBar: XCUIElement? = nil, bottomBar: XCUIElement? = nil,
                    towardsTop: Bool = false, file: StaticString = #filePath, line: UInt = #line) -> Bool {
        guard atlasReach(field, in: scrollView, window: window, navigationBar: navigationBar,
                         bottomBar: bottomBar, towardsTop: towardsTop, file: file, line: line) else { return false }
        field.tap()
        guard keyboards.firstMatch.waitForExistence(timeout: 8) else {
            XCTFail("Tapping the fully visible field did not open the keyboard: \(field.identifier)", file: file, line: line)
            return false
        }
        return true
    }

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
