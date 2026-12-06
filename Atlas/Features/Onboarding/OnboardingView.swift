import SwiftUI

/// Welcome is optional. All recording uses the same editors as everyday use.
struct OnboardingView: View {
    @Environment(\.dismiss) private var dismiss
    @AppStorage("atlas.onboarded") private var onboarded = false
    @AppStorage("atlas.onboardStep") private var savedStep = 0
    @AppStorage("atlas.onboardStarted") private var started = false

    var body: some View {
        ZStack {
            AtlasBackdrop(dim: 0.62)
            ScrollView {
                VStack(alignment: .leading, spacing: 26) {
                    Image(systemName: "circle.hexagongrid.fill").font(.largeTitle).foregroundStyle(AtlasColor.tint)
                    Text("Atlas").font(.largeTitle.bold())
                    Text("想起一条，就记一条。").font(.title2.bold())
                    Text("账户、邮箱、订阅和其他数字资产，知道多少就填多少。以后随时补充，Atlas 会把相关的信息连起来。")
                        .font(.body).foregroundStyle(AtlasColor.secondary)
                    VStack(alignment: .leading, spacing: 18) {
                        Label("只记得平台名，也能先保存账户", systemImage: "person.crop.circle")
                        Label("暂时分不清类型，就用随手记", systemImage: "square.and.pencil")
                        Label("需要时再补充邮箱、密码和到期日", systemImage: "link")
                    }.font(.body)
                    Button(action: finish) {
                        Text("开始使用").font(.headline).frame(maxWidth: .infinity, minHeight: 50)
                    }.buttonStyle(.borderedProminent).accessibilityIdentifier("atlas.onboarding.start")
                    Button("先看看，稍后记录", action: finish)
                        .frame(maxWidth: .infinity, minHeight: 44).accessibilityIdentifier("atlas.onboarding.skip")
                }.padding(28).padding(.top, 40)
            }
        }
    }
    private func finish() {
        onboarded = true; started = false; savedStep = 0
        dismiss()
    }
}
