import UIKit

@MainActor
enum SecureClipboard {
    /// iOS owns expiry. No delayed app timer can erase content copied afterwards.
    static func copy(_ value: String, expiresAfter: TimeInterval = 60) {
        write(value, expiresAfter: expiresAfter, now: Date()) { items, options in
            UIPasteboard.general.setItems(items, options: options)
        }
    }

    private static func write(_ value: String, expiresAfter: TimeInterval, now: Date,
                              writer: ([[String: Any]], [UIPasteboard.OptionsKey: Any]) -> Void) {
        writer([["public.utf8-plain-text": value]], [
            .localOnly: true,
            .expirationDate: now.addingTimeInterval(min(60, max(1, expiresAfter)))
        ])
    }

    #if DEBUG
    static func copyForTesting(_ value: String, expiresAfter: TimeInterval = 60, now: Date,
                               writer: ([[String: Any]], [UIPasteboard.OptionsKey: Any]) -> Void) {
        write(value, expiresAfter: expiresAfter, now: now, writer: writer)
    }
    #endif
}
