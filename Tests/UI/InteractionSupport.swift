import XCTest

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
