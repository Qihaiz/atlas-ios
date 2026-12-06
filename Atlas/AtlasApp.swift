import SwiftUI
import AppIntents

@main
struct AtlasApp: App {
    init() { AtlasShortcuts.updateAppShortcutParameters() }

    var body: some Scene {
        WindowGroup {
            RootView()
                .preferredColorScheme(.dark)
                .tint(AtlasColor.tint)
        }
    }
}
