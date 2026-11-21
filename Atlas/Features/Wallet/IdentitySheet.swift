import SwiftUI

struct IdentitySheet: View {
    let identity: Identity

    var body: some View {
        ScrollView {
            VStack(spacing: 22) {
                IdentityCardView(identity: identity, width: 300, focused: true)
                    .padding(.top, 30)

                HStack(spacing: 10) {
                    action("复制", "doc.on.doc", tint: AtlasColor.tint)
                    action("编辑", "square.and.pencil", tint: AtlasColor.tint)
                    action("删除", "trash", tint: AtlasColor.danger)
                }

                linkedSection
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 48)
        }
        .scrollIndicators(.hidden)
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(AtlasRadius.sheet)
        .presentationBackground(AtlasColor.bg)
    }

    private func action(_ title: String, _ symbol: String, tint: Color) -> some View {
        VStack(spacing: 6) {
            Image(systemName: symbol)
                .font(.system(size: 18, weight: .medium))
                .foregroundStyle(tint)
            Text(title)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(AtlasColor.label)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 13)
        .atlasGlass(cornerRadius: AtlasRadius.group)
    }

    private var linkedSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("用它注册或绑定的 \(identity.linked.count) 个网站与 App")
                .font(.system(size: 13))
                .foregroundStyle(AtlasColor.secondary)
                .padding(.horizontal, 4)

            VStack(spacing: 0) {
                ForEach(identity.linked) { app in
                    HStack(spacing: 13) {
                        RoundedRectangle(cornerRadius: AtlasRadius.icon, style: .continuous)
                            .fill(app.color)
                            .frame(width: 36, height: 36)

                        Text(app.name)
                            .font(AtlasFont.cell)
                            .foregroundStyle(AtlasColor.label)

                        Spacer(minLength: 0)

                        Image(systemName: "chevron.right")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(AtlasColor.tertiary)
                    }
                    .padding(.horizontal, 16)
                    .frame(minHeight: 52)
                    .overlay(alignment: .top) {
                        if app.id != identity.linked.first?.id {
                            Rectangle()
                                .fill(AtlasColor.separator)
                                .frame(height: 0.5)
                                .padding(.leading, 65)
                        }
                    }
                }
            }
            .background(
                AtlasColor.surface2,
                in: RoundedRectangle(cornerRadius: AtlasRadius.group, style: .continuous)
            )
        }
    }
}
