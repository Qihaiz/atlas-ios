import SwiftUI

// MARK: - 分区容器

struct SheetGroup<Content: View>: View {
    let content: Content

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    var body: some View {
        LazyVStack(spacing: 0) { content }
            .clipShape(RoundedRectangle(cornerRadius: AtlasRadius.group, style: .continuous))
            .atlasSurface()
    }
}

struct SheetHeader: View {
    let title: String

    var body: some View {
        Text(title)
            .font(.caption.weight(.medium))
            .foregroundStyle(AtlasColor.secondary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 18)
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

struct EditField: View {
    let label: String
    @Binding var text: String
    var placeholder: String = ""
    var keyboard: UIKeyboardType = .default
    var autocapitalize: TextInputAutocapitalization = .sentences
    var labelWidth: CGFloat = 70
    var identifier: String? = nil
    @Environment(\.dynamicTypeSize) private var dynamicType

    var body: some View {
        Group {
            if dynamicType.isAccessibilitySize {
                VStack(alignment: .leading, spacing: 8) { title; field }
            } else {
                HStack(spacing: 10) { title; Spacer(minLength: 4); field.multilineTextAlignment(.trailing) }
            }
        }
        .padding(.horizontal, 16).padding(.vertical, 8)
        .frame(minHeight: AtlasSpace.row)
    }
    private var title: some View {
        Text(label).font(AtlasFont.cell).foregroundStyle(AtlasColor.label)
            .fixedSize(horizontal: false, vertical: true)
    }
    private var field: some View {
        TextField(placeholder, text: $text)
            .font(AtlasFont.cell).foregroundStyle(AtlasColor.label)
            .keyboardType(keyboard).textInputAutocapitalization(autocapitalize).autocorrectionDisabled()
            .accessibilityLabel(label).accessibilityIdentifier(identifier ?? label)
    }
}

struct ValueRow: View {
    let title: String
    var value: String? = nil
    var chevron: Bool = false
    var tint: Color = AtlasColor.label
    var valueIdentifier: String? = nil
    var action: (() -> Void)? = nil

    var body: some View {
        Group {
            if let action {
                Button(action: action) { content }
                    .buttonStyle(RowButtonStyle())
                    .accessibilityIdentifier(title == "编辑" ? "atlas.detail.edit" : title.hasPrefix("删除") ? "atlas.detail.delete" : title)
            } else {
                content
            }
        }
    }

    private var content: some View {
        HStack(spacing: 10) {
            Text(title)
                .font(AtlasFont.cell)
                .foregroundStyle(tint)
            Spacer(minLength: 8)
            if let value, !value.isEmpty {
                let text = Text(value)
                    .font(AtlasFont.cell)
                    .foregroundStyle(AtlasColor.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .textSelection(.enabled)
                if let valueIdentifier {
                    text.accessibilityIdentifier(valueIdentifier)
                } else {
                    text
                }
            }
            if chevron {
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(AtlasColor.tertiary)
            }
        }
        .padding(.horizontal, 16)
        .frame(minHeight: AtlasSpace.row)
        .contentShape(Rectangle())
    }
}

/// 通用选择行：点开菜单
struct OptionRow<T: Hashable>: View {
    let title: String
    @Binding var selection: T
    let options: [T]
    let label: (T) -> String
    var placeholder: String = "未选择"
    var body: some View {
        Menu {
            ForEach(options, id: \.self) { option in
                Button { selection = option } label: {
                    if option == selection { Label(label(option).isEmpty ? placeholder : label(option), systemImage: "checkmark") }
                    else { Text(label(option).isEmpty ? placeholder : label(option)) }
                }
            }
        } label: {
            HStack(spacing: 10) {
                Text(title).foregroundStyle(AtlasColor.label)
                Spacer(minLength: 8)
                Text(label(selection).isEmpty ? placeholder : label(selection)).foregroundStyle(AtlasColor.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                Image(systemName: "chevron.up.chevron.down").font(.caption).foregroundStyle(AtlasColor.tertiary)
            }.font(AtlasFont.cell).padding(.horizontal, 16).padding(.vertical, 8)
                .frame(minHeight: AtlasSpace.row).contentShape(Rectangle())
        }.accessibilityLabel(title).accessibilityValue(label(selection).isEmpty ? placeholder : label(selection))
    }
}

/// 日期行：调用系统 DatePicker（compact）
struct DateRow: View {
    let title: String
    @Binding var date: Date
    var components: DatePickerComponents = .date

    var body: some View {
        HStack(spacing: 10) {
            Text(title)
                .font(AtlasFont.cell)
                .foregroundStyle(AtlasColor.label)
            Spacer(minLength: 8)
            DatePicker(title, selection: $date, displayedComponents: components)
                .labelsHidden()
                .datePickerStyle(.compact)
                .environment(\.locale, Locale(identifier: "zh_CN"))
        }
        .padding(.horizontal, 16)
        .frame(minHeight: AtlasSpace.row)
    }
}

struct ToggleRow: View {
    let title: String
    @Binding var isOn: Bool
    var tint: Color = AtlasColor.green

    var body: some View {
        HStack(spacing: 10) {
            Text(title)
                .font(AtlasFont.cell)
                .foregroundStyle(AtlasColor.label)
            Spacer(minLength: 8)
            Toggle(title, isOn: $isOn)
                .labelsHidden()
                .tint(tint)
        }
        .padding(.horizontal, 16)
        .frame(minHeight: AtlasSpace.row)
    }
}

struct CopyableValueRow: View {
    let title: String
    let value: String
    @Binding var copied: Bool
    var onCopy: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            Text(title)
                .font(AtlasFont.cell)
                .foregroundStyle(AtlasColor.label)
                .frame(width: 70, alignment: .leading)

            Text(value)
                .font(AtlasFont.cell)
                .foregroundStyle(AtlasColor.label)
                .lineLimit(1)
                .minimumScaleFactor(0.75)

            Spacer(minLength: 8)

            Button(action: onCopy) {
                Image(systemName: copied ? "checkmark" : "doc.on.doc")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(AtlasColor.tint)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .scaleEffect(copied ? 1.16 : 1)
            .animation(AtlasMotion.bounce, value: copied)
        }
        .padding(.horizontal, 16)
        .frame(minHeight: 54)
    }
}

// MARK: - 徽标

struct StatusBadge: View {
    let state: ExpiryState
    var showsIcon: Bool = false

    var body: some View {
        if case .none = state {
            EmptyView()
        } else {
            HStack(spacing: 3) {
                if showsIcon {
                    Image(systemName: iconName)
                        .font(.caption2.weight(.bold))
                }
                Text(state.shortTitle)
                    .font(.caption2.weight(.semibold))
            }
            .foregroundStyle(state.color)
            .padding(.horizontal, 7)
            .padding(.vertical, 3)
            .background(state.color.opacity(0.15), in: Capsule())
            .transition(.scale.combined(with: .opacity))
        }
    }

    private var iconName: String {
        switch state {
        case .overdue: return "exclamationmark.triangle.fill"
        case .urgent: return "clock.fill"
        default: return "clock"
        }
    }
}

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

struct EntityBadge: View {
    let kind: EntityKind
    var size: CGFloat = 40

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.28, style: .continuous)
                .fill(kind.color.opacity(0.18))
            Image(systemName: kind.symbol)
                .font(.system(size: size * 0.42, weight: .semibold))
                .foregroundStyle(kind.color)
        }
        .frame(width: size, height: size)
    }
}

// MARK: - Toast

struct ToastBanner: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let text: String?
    var actionTitle: String? = nil
    var action: (() -> Void)? = nil

    var body: some View {
        VStack {
            Spacer()
            if let text {
                HStack(spacing: 14) {
                    Text(text)
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.white)
                    if let actionTitle, let action {
                        Button(actionTitle, action: action)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(AtlasColor.tint)
                    }
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 12)
                .background(.ultraThinMaterial, in: Capsule())
                .overlay { Capsule().strokeBorder(Color.white.opacity(0.12), lineWidth: 0.5) }
                .padding(.bottom, 26)
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(reduceMotion ? nil : AtlasMotion.bounce, value: text)
        .allowsHitTesting(action != nil)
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

// MARK: - 导航按钮

struct SheetDoneButton: View {
    let title: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.subheadline.weight(.semibold))
                .padding(.horizontal, 14)
                .padding(.vertical, 7)
        }
        .buttonStyle(.borderedProminent)
        .buttonBorderShape(.capsule)
        .tint(AtlasColor.tint)
    }
}

// MARK: - 入场阶梯

struct StaggerIn: ViewModifier {
    let index: Int
    @State private var shown = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .opacity(shown ? 1 : 0)
            .offset(y: shown || reduceMotion ? 0 : 12)
            .onAppear {
                withAnimation(reduceMotion ? nil : AtlasMotion.smooth.delay(Double(index) * 0.04)) {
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

// MARK: - 行按压反馈

struct RowButtonStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(configuration.isPressed ? AtlasColor.fill : Color.clear)
            .animation(reduceMotion ? nil : AtlasMotion.quick, value: configuration.isPressed)
    }
}

/// 撤销提示：顶部横幅，不是底部小胶囊
struct UndoBanner: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let text: String?
    var fillsSpace = true
    var onUndo: () -> Void
    var onDismiss: () -> Void

    var body: some View {
        VStack {
            if let text {
                HStack(spacing: 10) {
                    Image(systemName: "trash.fill")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(AtlasColor.danger)

                    Text(text)
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(AtlasColor.label)
                        .lineLimit(1)

                    Spacer(minLength: 8)

                    Button("撤销") { onUndo() }
                        .accessibilityIdentifier("atlas.undo")
                        .frame(minHeight: 44)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.black)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(AtlasColor.label, in: Capsule())

                    Button { onDismiss() } label: {
                        Image(systemName: "xmark")
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(AtlasColor.tertiary)
                            .frame(width: 44, height: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("关闭撤销提示")
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.12), lineWidth: 0.5)
                }
                .shadow(color: .black.opacity(0.3), radius: 12, y: 6)
                .padding(.horizontal, 14)
                .padding(.top, 6)
                .transition(.move(edge: .top).combined(with: .opacity))
            }
            if fillsSpace { Spacer() }
        }
        .animation(reduceMotion ? nil : AtlasMotion.bounce, value: text)
        .allowsHitTesting(text != nil)
    }
}

/// A sheet has its own presentation layer; keep its undo action inside that layer.
struct UndoFeedbackModifier: ViewModifier {
    @EnvironmentObject private var store: Store

    func body(content: Content) -> some View {
        content.safeAreaInset(edge: .bottom, spacing: 0) {
            if store.undoMessage != nil {
                UndoBanner(text: store.undoMessage, fillsSpace: false) {
                    store.undo()
                } onDismiss: {
                    store.undoMessage = nil
                }
                .padding(.bottom, 8)
            }
        }
    }
}

extension View {
    func undoFeedback() -> some View { modifier(UndoFeedbackModifier()) }
}

/// 连续添加：保存后不退出，问「继续吗」
struct ContinueBar: View {
    let count: Int
    let isShown: Bool
    var onDone: () -> Void
    var onContinue: () -> Void

    var body: some View {
        Group {
            if isShown {
                HStack(spacing: 10) {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(AtlasColor.green)
                    Text("已添加 \(count) 个")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(AtlasColor.label)
                    Spacer(minLength: 8)
                    Button("完成", action: onDone)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(AtlasColor.secondary)
                    Button("继续添加", action: onContinue)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(AtlasColor.tint)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
                .background(.ultraThinMaterial, in: Capsule())
                .padding(.bottom, 18)
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(AtlasMotion.bounce, value: isShown)
    }
}


private struct StorageFailureAlert: ViewModifier {
    @EnvironmentObject private var store: Store
    @State private var message: String?
    func body(content: Content) -> some View {
        content
            .onChange(of: store.storageError) { _, error in
                if let error { message = error }
            }
            .alert("操作未完成", isPresented: Binding(get: { message != nil }, set: { if !$0 { message = nil } })) {
                Button("知道了", role: .cancel) { message = nil }
            } message: { Text(message ?? "") }
    }
}
extension View {
    func storageFailureAlert() -> some View { modifier(StorageFailureAlert()) }
}
