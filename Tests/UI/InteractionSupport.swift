import XCTest

@MainActor
private struct AtlasInteractionGeometry {
    var windowFrame: CGRect
    var navigationFrame: CGRect?
    var scrollFrame: CGRect
    var bottomFrame: CGRect?
    var keyboardVisible = false
    var keyboardFrame: CGRect?
    var keyboardBarFrame: CGRect?

    init(app: XCUIApplication, scrollView: XCUIElement, window: XCUIElement,
         navigationBar: XCUIElement?, bottomBar: XCUIElement?) {
        windowFrame = window.frame
        navigationFrame = navigationBar?.frame
        scrollFrame = scrollView.frame
        bottomFrame = Self.frameIfPresent(bottomBar)
        refreshKeyboard(in: app)
    }

    static func valid(_ frame: CGRect) -> Bool {
        !frame.isNull && !frame.isEmpty && frame.minX.isFinite && frame.minY.isFinite
            && frame.width.isFinite && frame.height.isFinite
    }

    private static func frameIfPresent(_ control: XCUIElement?) -> CGRect? {
        guard let control, control.exists else { return nil }
        let frame = control.frame
        return valid(frame) ? frame : nil
    }

    private mutating func refreshKeyboard(in app: XCUIApplication) {
        let keyboard = app.keyboards.firstMatch
        keyboardVisible = keyboard.exists
        keyboardFrame = keyboardVisible ? keyboard.frame : nil
        keyboardBarFrame = nil
        if keyboardVisible {
            let toolbar = app.toolbars.containing(.button, identifier: "收起键盘").firstMatch
            keyboardBarFrame = Self.frameIfPresent(toolbar)
                ?? Self.frameIfPresent(app.buttons["收起键盘"].firstMatch)
        }
    }

    mutating func refreshAfterScroll(in app: XCUIApplication, scrollView: XCUIElement,
                                     bottomBar: XCUIElement?) {
        // Preserve the normal path's cached geometry when no keyboard can be dismissed.
        guard keyboardVisible else { return }
        scrollFrame = scrollView.frame
        bottomFrame = Self.frameIfPresent(bottomBar)
        refreshKeyboard(in: app)
    }

    var viewport: CGRect {
        let base = windowFrame.intersection(scrollFrame)
        guard Self.valid(base) else { return .null }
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
}

extension XCUIApplication {
    /// Poll a read-only condition within one deadline. Known-prompt actions happen only
    /// between waits; the handler receives the remaining budget, never a new timeout.
    @MainActor
    private func atlasWaitWithInterruptions(for predicate: NSPredicate, object: XCUIElement,
                                           timeout: TimeInterval,
                                           handlingInterruption: @MainActor (TimeInterval) -> Bool,
                                           afterHandling: @MainActor () -> Void) -> Bool {
        let deadline = ProcessInfo.processInfo.systemUptime + timeout
        while true {
            let remaining = deadline - ProcessInfo.processInfo.systemUptime
            guard remaining > 0 else { return false }
            if handlingInterruption(remaining) { afterHandling() }
            guard ProcessInfo.processInfo.systemUptime < deadline else { return false }
            let satisfied = predicate.evaluate(with: object)
            guard ProcessInfo.processInfo.systemUptime < deadline else { return false }
            if satisfied { return true }
            let interval = min(0.25, deadline - ProcessInfo.processInfo.systemUptime)
            guard interval > 0 else { return false }
            let ready = XCTNSPredicateExpectation(predicate: predicate, object: object)
            let result = XCTWaiter.wait(for: [ready], timeout: interval)
            guard result == .completed || result == .timedOut else { return false }
            // Recheck the handler even when the condition completed: a system sheet may
            // have appeared while XCTest was waiting for the underlying control.
        }
    }

    /// Reach an element inside an explicitly identified foreground scroll container.
    /// A hittable sliver beneath fixed chrome is not a visible field. Static values may
    /// omit hit-testability, but must satisfy the same complete-frame visibility check.
    /// The optional handler returns true only after a known prompt was actually dismissed;
    /// a recognized prompt that cannot be handled must fail the calling test explicitly.
    @MainActor
    @discardableResult
    func atlasReach(_ element: XCUIElement, in scrollView: XCUIElement, window: XCUIElement,
                    navigationBar: XCUIElement? = nil, bottomBar: XCUIElement? = nil,
                    requiresHittable: Bool = true, towardsTop: Bool = false,
                    handlingInterruption: (@MainActor (_ timeout: TimeInterval) -> Bool)? = nil,
                    file: StaticString = #filePath, line: UInt = #line) -> Bool {
        _ = handlingInterruption?(8)
        guard (scrollView.exists || scrollView.waitForExistence(timeout: 8)),
              (window.exists || window.waitForExistence(timeout: 8)) else {
            XCTFail("The specified foreground scroll container or its window is missing.", file: file, line: line)
            return false
        }
        if let navigationBar, !navigationBar.exists && !navigationBar.waitForExistence(timeout: 8) {
            XCTFail("The specified foreground navigation bar is missing.", file: file, line: line)
            return false
        }
        var geometry = AtlasInteractionGeometry(app: self, scrollView: scrollView, window: window,
                                                navigationBar: navigationBar, bottomBar: bottomBar)
        func refreshAllGeometry() {
            geometry = AtlasInteractionGeometry(app: self, scrollView: scrollView, window: window,
                                                 navigationBar: navigationBar, bottomBar: bottomBar)
        }

        // The entry check and each post-drag check cover all nine observations without
        // querying the same known prompt twice at adjacent boundaries. Never reset the budget.
        for attempt in 0...8 {
            let visible = geometry.viewport
            guard AtlasInteractionGeometry.valid(visible) else {
                XCTFail("The specified scroll container has no unobscured viewport.", file: file, line: line)
                return false
            }
            let targetFrame = element.exists ? element.frame : .null
            if AtlasInteractionGeometry.valid(targetFrame), visible.contains(targetFrame) {
                if !requiresHittable || element.isHittable { return true }
                let predicate = NSPredicate(format: "hittable == true")
                let activated: Bool
                if let handlingInterruption {
                    let reachable = NSPredicate(format: "exists == true AND hittable == true")
                    activated = atlasWaitWithInterruptions(for: reachable, object: element, timeout: 8,
                                                           handlingInterruption: handlingInterruption,
                                                           afterHandling: refreshAllGeometry)
                } else {
                    let ready = XCTNSPredicateExpectation(predicate: predicate, object: element)
                    activated = XCTWaiter.wait(for: [ready], timeout: 8) == .completed
                }
                guard activated, element.exists, geometry.viewport.contains(element.frame) else {
                    XCTFail("The fully visible control cannot be activated; viewport \(geometry.viewport).", file: file, line: line)
                    return false
                }
                return true
            }
            guard attempt < 8 else {
                XCTFail("Control did not become fully visible after eight drags; target \(targetFrame), viewport \(visible)",
                        file: file, line: line)
                return false
            }
            if AtlasInteractionGeometry.valid(targetFrame), targetFrame.width > visible.width || targetFrame.height > visible.height {
                XCTFail("The complete control cannot fit in the viewport; target \(targetFrame), viewport \(visible).", file: file, line: line)
                return false
            }

            // Known geometry determines direction. The caller's hint is only for a lazy
            // element that has not yet materialized and therefore has no usable frame.
            let moveTowardsTop = AtlasInteractionGeometry.valid(targetFrame) ? targetFrame.minY < visible.minY : towardsTop
            let startY = visible.minY + visible.height * (moveTowardsTop ? 0.25 : 0.75)
            let endY = visible.minY + visible.height * (moveTowardsTop ? 0.75 : 0.25)
            let origin = scrollView.coordinate(withNormalizedOffset: .zero)
            origin.withOffset(CGVector(dx: visible.midX - geometry.scrollFrame.minX, dy: startY - geometry.scrollFrame.minY))
                .press(forDuration: 0.05,
                       thenDragTo: origin.withOffset(CGVector(dx: visible.midX - geometry.scrollFrame.minX, dy: endY - geometry.scrollFrame.minY)))
            if handlingInterruption?(8) == true {
                refreshAllGeometry()
            } else {
                geometry.refreshAfterScroll(in: self, scrollView: scrollView, bottomBar: bottomBar)
            }
        }
        return false
    }

    /// Ordinary focus only: no keyboard-focus KVC, forced coordinate activation, or input injection.
    @MainActor
    @discardableResult
    func atlasFocus(_ field: XCUIElement, in scrollView: XCUIElement, window: XCUIElement,
                    navigationBar: XCUIElement? = nil, bottomBar: XCUIElement? = nil,
                    towardsTop: Bool = false,
                    handlingInterruption: (@MainActor (_ timeout: TimeInterval) -> Bool)? = nil,
                    file: StaticString = #filePath, line: UInt = #line) -> Bool {
        guard atlasReach(field, in: scrollView, window: window, navigationBar: navigationBar,
                         bottomBar: bottomBar, towardsTop: towardsTop,
                         handlingInterruption: handlingInterruption, file: file, line: line) else { return false }
        var refreshedGeometry: AtlasInteractionGeometry?
        func refreshAllGeometry() {
            refreshedGeometry = AtlasInteractionGeometry(app: self, scrollView: scrollView, window: window,
                                                          navigationBar: navigationBar, bottomBar: bottomBar)
        }
        func stillVisible() -> Bool {
            guard let geometry = refreshedGeometry else { return true }
            guard field.exists else { return false }
            let frame = field.frame
            return AtlasInteractionGeometry.valid(geometry.viewport) && AtlasInteractionGeometry.valid(frame)
                && geometry.viewport.contains(frame) && field.isHittable
        }
        if handlingInterruption?(8) == true {
            refreshAllGeometry()
            guard stillVisible() else {
                XCTFail("The field is no longer fully visible after the known prompt was dismissed.", file: file, line: line)
                return false
            }
        }
        field.tap()
        let keyboard = keyboards.firstMatch
        let keyboardOpened: Bool
        if let handlingInterruption {
            keyboardOpened = atlasWaitWithInterruptions(for: NSPredicate(format: "exists == true"), object: keyboard,
                                                        timeout: 8, handlingInterruption: handlingInterruption,
                                                        afterHandling: refreshAllGeometry)
        } else {
            keyboardOpened = keyboard.exists || keyboard.waitForExistence(timeout: 8)
        }
        guard keyboardOpened else {
            XCTFail("Tapping the fully visible field did not open the keyboard.", file: file, line: line)
            return false
        }
        if refreshedGeometry?.keyboardVisible == false { refreshAllGeometry() }
        guard stillVisible() else {
            XCTFail("The field is no longer fully visible after the known prompt was dismissed.", file: file, line: line)
            return false
        }
        return true
    }

    /// Expand the system's collapsed tab bar through its visible selected button before switching tabs.
    @MainActor
    func atlasSelectTab(_ title: String, file: StaticString = #filePath, line: UInt = #line) {
        let bar = tabBars.firstMatch
        guard bar.exists || bar.waitForExistence(timeout: 10) else {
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
        guard target.exists || target.waitForExistence(timeout: 10) else {
            XCTFail("The requested tab is missing: \(title).", file: file, line: line)
            return
        }
        let reachable = XCTNSPredicateExpectation(predicate: NSPredicate(format: "hittable == true"), object: target)
        guard target.isHittable || XCTWaiter.wait(for: [reachable], timeout: 8) == .completed else {
            XCTFail("The requested tab cannot be tapped: \(title).", file: file, line: line)
            return
        }
        target.tap()
        if target.exists && target.isSelected { return }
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
                          "The field was not fully cleared.", file: file, line: line)
        }
        if !text.isEmpty { typeText(text) }
        let actual = value as? String ?? ""
        if text.isEmpty {
            XCTAssertTrue(actual.isEmpty || actual == placeholderValue, file: file, line: line)
        } else {
            // SwiftUI may still expose the penultimate keystroke. Never type twice.
            if actual != text {
                let settled = XCTNSPredicateExpectation(predicate: NSPredicate(format: "value == %@", text), object: self)
                XCTAssertEqual(XCTWaiter.wait(for: [settled], timeout: 3), .completed,
                               "Typed text did not settle to the intended value.", file: file, line: line)
                XCTAssertEqual(value as? String, text, "Typed text differs from the intended value.", file: file, line: line)
            }
        }
    }
}
