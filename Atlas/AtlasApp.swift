import SwiftUI

@main
struct AtlasApp: App {
    var body: some Scene {
        WindowGroup {
            RootView()
                .preferredColorScheme(.dark)
                .tint(AtlasColor.tint)
        }
    }
}
