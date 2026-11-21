import SwiftUI

struct RootView: View {
    @StateObject private var store = Store()
    @State private var selection: Int = 0

    var body: some View {
        TabView(selection: $selection) {
            Tab("卡包", systemImage: "creditcard.fill", value: 0) {
                HomeView()
            }
            Tab("实体", systemImage: "square.stack.3d.up.fill", value: 1) {
                EntitiesView()
            }
            Tab("关系", systemImage: "point.3.connected.trianglepath.dotted", value: 2) {
                ThreadsView()
            }
        }
        .environmentObject(store)
        .tint(AtlasColor.tint)
    }
}
