import SwiftUI

// MARK: - 分组容器（对应 .group：14–16 圆角、#2C2C2E 底、0.5px 分隔线）

struct SheetGroup<Content: View>: View {
    let content: Content

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    var body: some View {
        VStack(spacing: 0) { content }
            .background(
                AtlasColor.surface2,
                in: RoundedRectangle(cornerRadius: 16, style: .continuous)
            )
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}

struct SheetHeader: View {
    let title: String

    var body: some View {
        Text(title)
            .font(.system(size: 13))
            .foregroundStyle(AtlasColor.secondary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 16)
    }
}

struct SheetDivider: View {
    var inset: CGFloat = 16

    var body: some View {
        Rectangle()
            .fill(AtlasColor.separator)
            .frame(height: 0.5)
            .padding(.leading, inset)
    }
}

// MARK: - 行

/// 文本输入行：左侧标签 + 右侧输入框
struct EditField: View {
    let label: String
    @Binding var text: String
    var placeholder: String = ""
    var keyboard: UIKeyboardType = .default
    var autocapitalize: TextInputAutocapitalization = .sentences

    var body: some View {
        HStack(spacing: 12) {
            Text(label)
                .font(AtlasFont.cell)
                .foregroundStyle(AtlasColor.label)
                .frame(width: 76, alignment: .leading)

            TextField(placeholder, text: $text)
                .font(AtlasFont.cell)
                .foregroundStyle(AtlasColor.label)
                .keyboardType(keyboard)
                .textInputAutocapitalization(autocapitalize)
                .autocorrectionDisabled()
                .multilineTextAlignment(.trailing)
        }
        .padding(.horizontal, 16)
        .frame(minHeight: 54)
    }
}

/// 纯标签行（右侧可选值），可点
struct ValueRow: View {
    let title: String
    var value: String? = nil
    var chevron: Bool = false
    var tint: Color = AtlasColor.label
    var action: (() -> Void)? = nil

    var body: some View {
        Group {
            if let action {
                Button(action: action) { content }
                    .buttonStyle(RowButtonStyle())
            } else {
                content
            }
        }
    }

    private var content: some View {
        HStack(spacing: 12) {
            Text(title)
                .font(AtlasFont.cell)
                .foregroundStyle(tint)
            Spacer(minLength: 8)
            if let value {
                Text(value)
                    .font(AtlasFont.cell)
                    .foregroundStyle(AtlasColor.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
            if chevron {
                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(AtlasColor.tertiary)
            }
        }
        .padding(.horizontal, 16)
        .frame(minHeight: 54)
        .contentShape(Rectangle())
    }
}

/// 号码 / 地址行：可复制
struct CopyableValueRow: View {
    let title: String
    let value: String
    @Binding var copied: Bool
    var onCopy: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Text(title)
                .font(AtlasFont.cell)
                .foregroundStyle(AtlasColor.label)
                .frame(width: 76, alignment: .leading)

            Text(value)
                .font(AtlasFont.cell)
                .foregroundStyle(AtlasColor.label)
                .lineLimit(1)
                .minimumScaleFactor(0.75)

            Spacer(minLength: 8)

            Button {
                onCopy()
            } label: {
                Image(systemName: copied ? "checkmark" : "doc.on.doc")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(copied ? AtlasColor.tint : AtlasColor.tint)
                    .frame(width: 34, height: 34)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .scaleEffect(copied ? 1.15 : 1)
            .animation(AtlasMotion.bounce, value: copied)
        }
        .padding(.horizontal, 16)
        .frame(minHeight: 58)
    }
}

/// 身份图标（圆形彩色底 + 信封/芯片）
struct IdentityBadge: View {
    let identity: Identity
    var size: CGFloat = 40

    var body: some View {
        ZStack {
            Circle().fill(identity.skin.gradient)
            Image(systemName: identity.kind.symbol)
                .font(.system(size: size * 0.40, weight: .semibold))
                .foregroundStyle(.white)
        }
        .frame(width: size, height: size)
    }
}

// MARK: - Toast

struct ToastBanner: View {
    let text: String?

    var body: some View {
        VStack {
            Spacer()
            if let text {
                Text(text)
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 18)
                    .padding(.vertical, 11)
                    .background(.ultraThinMaterial, in: Capsule())
                    .overlay { Capsule().strokeBorder(Color.white.opacity(0.12), lineWidth: 0.5) }
                    .padding(.bottom, 30)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(AtlasMotion.bounce, value: text)
        .allowsHitTesting(false)
    }
}

@MainActor
func flashToast(_ binding: Binding<String?>, _ text: String) {
    binding.wrappedValue = text
    Task {
        try? await Task.sleep(nanoseconds: 1_600_000_000)
        if binding.wrappedValue == text {
            binding.wrappedValue = nil
        }
    }
}

// MARK: - 导航栏按钮

struct SheetDoneButton: View {
    let title: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 15, weight: .semibold))
                .padding(.horizontal, 14)
                .padding(.vertical, 7)
        }
        .buttonStyle(.borderedProminent)
        .buttonBorderShape(.capsule)
        .tint(AtlasColor.tint)
    }
}

// MARK: - 入场阶梯（40ms 递进，对应 motion-guide §7）

struct StaggerIn: ViewModifier {
    let index: Int
    @State private var shown = false

    func body(content: Content) -> some View {
        content
            .opacity(shown ? 1 : 0)
            .offset(y: shown ? 0 : 14)
            .onAppear {
                withAnimation(AtlasMotion.smooth.delay(Double(index) * 0.04)) {
                    shown = true
                }
            }
    }
}

extension View {
    func staggerIn(_ index: Int) -> some View {
        modifier(StaggerIn(index: index))
    }
}

