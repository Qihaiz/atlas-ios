import SwiftUI

// MARK: - 新手引导：五步把家底搬进来

struct OnboardingView: View {
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss

    @AppStorage("atlas.onboarded") private var onboarded = false
    @AppStorage("atlas.onboardStep") private var savedStep = 0
    @AppStorage("atlas.onboardStarted") private var started = false

    enum Step: Int, CaseIterable {
        case identity = 0
        case platform = 1
        case account = 2
        case asset = 3
        case done = 4

        var title: String {
            switch self {
            case .identity: return "加身份"
            case .platform: return "挑平台"
            case .account: return "绑账户"
            case .asset: return "记资产"
            case .done: return "收个尾"
            }
        }

        var hint: String {
            switch self {
            case .identity: return "邮箱和手机号，是你所有账号的根。"
            case .platform: return "常去的网站、App，一次勾完。"
            case .account: return "哪个平台的哪个号，用哪个身份注册的。"
            case .asset: return "卡、服务器、订阅、域名，有就记，没有先跳过。"
            case .done: return "先记这一层，剩下的随时补。"
            }
        }
    }

    @State private var showWelcome = true
    @State private var step: Step = .identity

    var body: some View {
        ZStack {
            AtlasBackdrop(dim: 0.62)

            if showWelcome {
                welcome
                    .transition(.opacity.combined(with: .scale(scale: 0.98)))
            } else {
                VStack(spacing: 0) {
                    progressBar
                    ScrollView {
                        VStack(alignment: .leading, spacing: 18) {
                            header
                            switch step {
                            case .identity: IdentityStep {
                                advance(to: .platform)
                            }
                            case .platform: PlatformStep {
                                advance(to: .account)
                            }
                            case .account: AccountStep {
                                advance(to: .asset)
                            }
                            case .asset: AssetStep {
                                advance(to: .done)
                            }
                            case .done: FinishStep { finish() } onBack: {
                                advance(to: .asset)
                            }
                            }
                        }
                        .padding(.horizontal, 20)
                        .padding(.top, 8)
                        .padding(.bottom, 60)
                    }
                    .scrollIndicators(.hidden)
                }
                .transition(.opacity)
            }
        }
        .storageFailureAlert()
        .onAppear {
            if started || savedStep > 0 {
                step = Step(rawValue: savedStep) ?? .identity
                showWelcome = false
            }
        }
    }

    // MARK: 欢迎

    private var welcome: some View {
        VStack(alignment: .leading, spacing: 22) {
            Spacer(minLength: 30)

            HStack(spacing: 12) {
                Image(systemName: "circle.hexagongrid.fill")
                    .font(.system(size: 26, weight: .semibold))
                    .foregroundStyle(AtlasColor.tint)
                Text("Atlas")
                    .font(.system(size: 28, weight: .bold))
                    .foregroundStyle(AtlasColor.label)
            }

            VStack(alignment: .leading, spacing: 10) {
                Text("先把家底搬进来")
                    .font(.system(size: 30, weight: .bold))
                    .foregroundStyle(AtlasColor.label)
                Text("五步：身份 → 平台 → 账户 → 资产 → 收尾。\n每加完一样都会问你要不要接着加，中途退出下次接着来。")
                    .font(.system(size: 14))
                    .foregroundStyle(AtlasColor.secondary)
                    .lineSpacing(4)
            }

            VStack(alignment: .leading, spacing: 12) {
                bullet("person.fill", "身份", "邮箱、手机号")
                bullet("square.grid.2x2.fill", "平台", "微信、GitHub、AWS…")
                bullet("person.crop.circle.fill", "账户", "谁在哪个平台注册的")
                bullet("creditcard.fill", "资产", "卡、服务器、订阅、域名")
            }
            .padding(16)
            .atlasSurface()

            Spacer(minLength: 12)

            VStack(spacing: 10) {
                Button {
                    started = true
                    savedStep = 0
                    withAnimation(AtlasMotion.cover) { showWelcome = false }
                } label: {
                    Text(store.isEmpty ? "开始记录" : "继续记录")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 52)
                        .background(AtlasColor.tint, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                }
                .buttonStyle(.plain)

                Button {
                    onboarded = true
                    dismiss()
                } label: {
                    Text("暂时跳过")
                        .font(.system(size: 15, weight: .medium))
                        .foregroundStyle(AtlasColor.label)
                        .frame(maxWidth: .infinity)
                        .frame(height: 50)
                        .atlasGlass(cornerRadius: 16)
                }
                .buttonStyle(.plain)

                Text("已经有备份？跳过引导，去 设置 → 导入备份。")
                    .font(.system(size: 12))
                    .foregroundStyle(AtlasColor.tertiary)
                    .padding(.top, 2)
            }
        }
        .padding(.horizontal, 22)
        .padding(.bottom, 40)
    }

    private func bullet(_ symbol: String, _ title: String, _ detail: String) -> some View {
        HStack(spacing: 12) {
            Image(systemName: symbol)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(AtlasColor.tint)
                .frame(width: 30, height: 30)
                .background(AtlasColor.tint.opacity(0.14), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            Text(title)
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(AtlasColor.label)
                .frame(width: 52, alignment: .leading)
            Text(detail)
                .font(.system(size: 13))
                .foregroundStyle(AtlasColor.secondary)
            Spacer(minLength: 0)
        }
    }

    // MARK: 进度

    private var progressBar: some View {
        VStack(spacing: 10) {
            HStack(spacing: 8) {
                ForEach(Step.allCases, id: \.rawValue) { item in
                    Capsule()
                        .fill(item.rawValue <= step.rawValue ? AtlasColor.tint : AtlasColor.fill)
                        .frame(height: 3)
                }
            }
            .padding(.horizontal, 20)

            HStack {
                Text("第 \(step.rawValue + 1) / 5 步")
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(AtlasColor.tertiary)
                Spacer()
                Button("跳过引导") {
                    onboarded = true
                    dismiss()
                }
                .font(.system(size: 12.5, weight: .medium))
                .foregroundStyle(AtlasColor.secondary)
            }
            .padding(.horizontal, 20)
        }
        .padding(.top, 14)
        .padding(.bottom, 4)
        .animation(AtlasMotion.smooth, value: step)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(step.title)
                .font(.system(size: 26, weight: .bold))
                .foregroundStyle(AtlasColor.label)
            Text(step.hint)
                .font(.system(size: 13))
                .foregroundStyle(AtlasColor.secondary)
        }
    }

    private func advance(to next: Step) {
        savedStep = next.rawValue
        withAnimation(AtlasMotion.cover) { step = next }
    }

    private func finish() {
        savedStep = 0
        started = false
        onboarded = true
        dismiss()
    }
}

// MARK: - 公共零件

/// 一行输入
private struct GuideField: View {
    let title: String
    let placeholder: String
    @Binding var text: String
    var keyboard: UIKeyboardType = .default
    var note: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Text(title)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(AtlasColor.secondary)
                if let note, !note.isEmpty {
                    Text(note)
                        .font(.system(size: 11.5))
                        .foregroundStyle(AtlasColor.tint)
                }
                Spacer(minLength: 0)
            }
            TextField(placeholder, text: $text)
                .font(.system(size: 15))
                .foregroundStyle(AtlasColor.label)
                .keyboardType(keyboard)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .padding(.horizontal, 13)
                .frame(height: 44)
                .background(AtlasColor.fill, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
    }
}

/// 底部「已加 N 个 / 再加一个 / 下一步」
private struct GuideBar: View {
    let count: Int
    let unit: String
    let onAdd: () -> Void
    let onNext: () -> Void

    var body: some View {
        VStack(spacing: 10) {
            if count > 0 {
                HStack(spacing: 8) {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(AtlasColor.green)
                    Text("已加 \(count) 个\(unit)")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(AtlasColor.label)
                    Spacer(minLength: 0)
                }
                .transition(.opacity)
            }

            HStack(spacing: 10) {
                Button(action: onAdd) {
                    Text(count > 0 ? "再加一个" : "先跳过这步")
                        .font(.system(size: 15, weight: .medium))
                        .foregroundStyle(AtlasColor.label)
                        .frame(maxWidth: .infinity)
                        .frame(height: 48)
                        .atlasGlass(cornerRadius: 15)
                }
                .buttonStyle(.plain)

                Button(action: onNext) {
                    Text("下一步")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 48)
                        .background(AtlasColor.tint, in: RoundedRectangle(cornerRadius: 15, style: .continuous))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.top, 6)
        .animation(AtlasMotion.smooth, value: count)
    }
}

// MARK: - 第 1 步 身份

private struct IdentityStep: View {
    @EnvironmentObject private var store: Store
    let onNext: () -> Void

    @State private var kind: IdentityKind = .email
    @State private var value = ""
    @State private var added = 0

    private var preview: String {
        switch kind {
        case .email: return InputFormat.email(value)
        case .phone: return InputFormat.phoneDisplay(value)
        }
    }

    private var detected: String? {
        guard kind == .email, let domain = preview.split(separator: "@").last.map(String.init) else { return nil }
        return PlatformPreset.match(domain: domain)?.name
    }

    private var canAdd: Bool {
        InputFormat.validIdentity(value, kind: kind)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 8) {
                kindPill(.email, "邮箱", "envelope.fill")
                kindPill(.phone, "手机号", "simcard.fill")
                Spacer(minLength: 0)
            }

            GuideField(
                title: kind == .email ? "邮箱地址" : "手机号",
                placeholder: kind == .email ? "你的常用邮箱" : "本机号码或 +86…",
                text: $value,
                keyboard: kind == .email ? .emailAddress : .phonePad,
                note: detected
            )

            if !value.isEmpty, preview != value.trimmingCharacters(in: .whitespaces), canAdd {
                Text("保存为 \(preview)")
                    .font(.system(size: 12))
                    .foregroundStyle(AtlasColor.tertiary)
            }

            Button(action: add) {
                Text("加入")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(canAdd ? .white : AtlasColor.tertiary)
                    .frame(maxWidth: .infinity)
                    .frame(height: 48)
                    .background(
                        canAdd ? AtlasColor.tint : AtlasColor.fill,
                        in: RoundedRectangle(cornerRadius: 15, style: .continuous)
                    )
            }
            .buttonStyle(.plain)
            .disabled(!canAdd)

            if !store.identities.isEmpty {
                ScrollView(.horizontal) {
                    HStack(spacing: 8) {
                        ForEach(store.identities) { identity in
                            HStack(spacing: 6) {
                                Image(systemName: identity.kind.symbol)
                                    .font(.system(size: 11, weight: .semibold))
                                Text(identity.label.isEmpty ? identity.value : identity.label)
                                    .font(.system(size: 12.5))
                                    .lineLimit(1)
                            }
                            .foregroundStyle(AtlasColor.label)
                            .padding(.horizontal, 11)
                            .padding(.vertical, 7)
                            .background(AtlasColor.fill, in: Capsule())
                        }
                    }
                    .padding(.vertical, 2)
                }
                .scrollIndicators(.hidden)
            }

            GuideBar(count: added, unit: kind.title, onAdd: {}, onNext: onNext)
        }
    }

    private func kindPill(_ target: IdentityKind, _ title: String, _ symbol: String) -> some View {
        Button {
            withAnimation(AtlasMotion.quick) {
                kind = target
                value = ""
            }
        } label: {
            HStack(spacing: 6) {
                Image(systemName: symbol)
                    .font(.system(size: 12, weight: .semibold))
                Text(title)
                    .font(.system(size: 13.5, weight: .medium))
            }
            .foregroundStyle(kind == target ? Color.white : AtlasColor.secondary)
            .padding(.horizontal, 14)
            .padding(.vertical, 9)
            .background(
                kind == target ? AtlasColor.tint : AtlasColor.fill,
                in: Capsule()
            )
        }
        .buttonStyle(.plain)
    }

    private func add() {
        guard canAdd else { return }
        let skin: AtlasSkin = kind == .email ? .deepSea : .lime
        let stored = kind == .email ? InputFormat.email(value) : InputFormat.phoneStored(value)
        guard store.add(Identity(kind: kind, value: stored, label: detected ?? "", skin: skin)) else { return }
        withAnimation(AtlasMotion.bounce) {
            added += 1
            value = ""
        }
    }
}

// MARK: - 第 2 步 平台

private struct PlatformStep: View {
    @EnvironmentObject private var store: Store
    let onNext: () -> Void

    @State private var picked: Set<String> = []
    @State private var query = ""
    @State private var added = 0

    private let suggestions = [
        "微信", "支付宝", "淘宝", "GitHub", "Google", "Apple",
        "Microsoft", "Cloudflare", "Amazon AWS", "OpenAI", "Telegram", "X"
    ]

    private var results: [PlatformPreset] {
        let keyword = query.trimmingCharacters(in: .whitespaces).lowercased()
        guard !keyword.isEmpty else {
            let pickedSuggestions = suggestions.compactMap { name in
                PlatformPreset.all.first { $0.name == name }
            }
            return pickedSuggestions.isEmpty ? Array(PlatformPreset.all.prefix(24)) : pickedSuggestions
        }
        return PlatformPreset.all.filter {
            $0.name.lowercased().contains(keyword) || $0.domain.lowercased().contains(keyword)
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(AtlasColor.tertiary)
                TextField("搜平台名或域名", text: $query)
                    .font(.system(size: 14))
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                if !query.isEmpty {
                    Button { query = "" } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(AtlasColor.tertiary)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 12)
            .frame(height: 42)
            .background(AtlasColor.fill, in: RoundedRectangle(cornerRadius: 12, style: .continuous))

            Text(query.isEmpty ? "常用" : "找到 \(results.count) 个")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(AtlasColor.tertiary)

            LazyVGrid(columns: [GridItem(.adaptive(minimum: 104), spacing: 8)], spacing: 8) {
                ForEach(results) { preset in
                    chip(preset)
                }
            }

            Button(action: commit) {
                Text(picked.isEmpty ? "一个都没选" : "加入 \(picked.count) 个平台")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(picked.isEmpty ? AtlasColor.tertiary : .white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 48)
                    .background(
                        picked.isEmpty ? AtlasColor.fill : AtlasColor.tint,
                        in: RoundedRectangle(cornerRadius: 15, style: .continuous)
                    )
            }
            .buttonStyle(.plain)
            .disabled(picked.isEmpty)

            GuideBar(count: added, unit: "平台", onAdd: {}, onNext: onNext)
        }
    }

    private func chip(_ preset: PlatformPreset) -> some View {
        let isOn = picked.contains(preset.domain)
        let exists = store.platforms.contains { $0.domain == preset.domain }
        return Button {
            withAnimation(AtlasMotion.quick) {
                if isOn { picked.remove(preset.domain) } else { picked.insert(preset.domain) }
            }
        } label: {
            HStack(spacing: 7) {
                PlatformTile(
                    platform: Platform(name: preset.name, domain: preset.domain, category: preset.category, hex: preset.hex),
                    size: 22
                )
                Text(preset.name)
                    .font(.system(size: 12.5, weight: isOn ? .semibold : .regular))
                    .foregroundStyle(AtlasColor.label)
                    .lineLimit(1)
                Spacer(minLength: 0)
                if exists || isOn {
                    Image(systemName: "checkmark")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(AtlasColor.tint)
                }
            }
            .padding(.horizontal, 9)
            .frame(height: 38)
            .background(
                isOn ? AtlasColor.tint.opacity(0.16) : AtlasColor.fill,
                in: RoundedRectangle(cornerRadius: 11, style: .continuous)
            )
            .overlay {
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .strokeBorder(isOn ? AtlasColor.tint : Color.clear, lineWidth: 1)
            }
        }
        .buttonStyle(.plain)
    }

    private func commit() {
        for domain in picked {
            guard let preset = PlatformPreset.all.first(where: { $0.domain == domain }) else { continue }
            guard !store.platforms.contains(where: { $0.domain == domain }) else { continue }
            guard store.upsert(Platform(from: preset)) else { return }
        }
        withAnimation(AtlasMotion.bounce) {
            added += picked.count
            picked.removeAll()
            query = ""
            added = store.platforms.count
        }
    }
}

// MARK: - 第 3 步 账户

private struct AccountStep: View {
    @EnvironmentObject private var store: Store
    let onNext: () -> Void

    @State private var platformID: UUID?
    @State private var username = ""
    @State private var identityIDs: Set<UUID> = []
    @State private var added = 0

    private var platform: Platform? {
        guard let platformID else { return nil }
        return store.platforms.first { $0.id == platformID }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            if store.platforms.isEmpty {
                VStack(alignment: .leading, spacing: 10) {
                    Text("还没有平台")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(AtlasColor.label)
                    Text("账户要挂在平台上。先回上一步挑几个常用的。")
                        .font(.system(size: 13))
                        .foregroundStyle(AtlasColor.secondary)
                }
                .padding(16)
                .atlasSurface()

                GuideBar(count: added, unit: "账户", onAdd: {}, onNext: onNext)
            } else {
                Text("选平台")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(AtlasColor.tertiary)

                ScrollView(.horizontal) {
                    HStack(spacing: 8) {
                        ForEach(store.platforms) { item in
                            Button {
                                withAnimation(AtlasMotion.quick) { platformID = item.id }
                            } label: {
                                HStack(spacing: 7) {
                                    PlatformTile(platform: item, size: 22)
                                    Text(item.name)
                                        .font(.system(size: 12.5, weight: platformID == item.id ? .semibold : .regular))
                                        .foregroundStyle(AtlasColor.label)
                                        .lineLimit(1)
                                }
                                .padding(.horizontal, 10)
                                .frame(height: 38)
                                .background(
                                    platformID == item.id ? AtlasColor.tint.opacity(0.16) : AtlasColor.fill,
                                    in: Capsule()
                                )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.vertical, 2)
                }
                .scrollIndicators(.hidden)

                GuideField(
                    title: platform.map { "在 \($0.name) 的用户名" } ?? "用户名",
                    placeholder: "手机号 / 邮箱 / 昵称",
                    text: $username
                )

                if !store.identities.isEmpty {
                    Text("用哪个身份注册的")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(AtlasColor.tertiary)

                    ScrollView(.horizontal) {
                        HStack(spacing: 8) {
                            ForEach(store.identities) { identity in
                                let isOn = identityIDs.contains(identity.id)
                                Button {
                                    withAnimation(AtlasMotion.quick) {
                                        if isOn { identityIDs.remove(identity.id) } else { identityIDs.insert(identity.id) }
                                    }
                                } label: {
                                    HStack(spacing: 6) {
                                        Image(systemName: identity.kind.symbol)
                                            .font(.system(size: 11, weight: .semibold))
                                        Text(identity.label.isEmpty ? identity.value : identity.label)
                                            .font(.system(size: 12.5))
                                            .lineLimit(1)
                                    }
                                    .foregroundStyle(AtlasColor.label)
                                    .padding(.horizontal, 11)
                                    .padding(.vertical, 7)
                                    .background(
                                        isOn ? AtlasColor.tint.opacity(0.16) : AtlasColor.fill,
                                        in: Capsule()
                                    )
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.vertical, 2)
                    }
                    .scrollIndicators(.hidden)
                }

                Button(action: add) {
                    Text("加入账户")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(canAdd ? .white : AtlasColor.tertiary)
                        .frame(maxWidth: .infinity)
                        .frame(height: 48)
                        .background(
                            canAdd ? AtlasColor.tint : AtlasColor.fill,
                            in: RoundedRectangle(cornerRadius: 15, style: .continuous)
                        )
                }
                .buttonStyle(.plain)
                .disabled(!canAdd)

                GuideBar(count: added, unit: "账户", onAdd: {}, onNext: onNext)
            }
        }
    }

    private var canAdd: Bool {
        platformID != nil && !username.trimmingCharacters(in: .whitespaces).isEmpty
    }

    private func add() {
        guard let platformID, canAdd else { return }
        var account = Account(platformID: platformID)
        account.username = username.trimmingCharacters(in: .whitespaces)
        account.identityIDs = Array(identityIDs)
        guard store.upsert(account) else { return }
        withAnimation(AtlasMotion.bounce) {
            added += 1
            username = ""
            identityIDs = []
        }
    }
}

// MARK: - 第 4 步 资产

private struct AssetStep: View {
    @EnvironmentObject private var store: Store
    let onNext: () -> Void

    @State private var kind: EntityKind = .card
    @State private var name = ""
    @State private var brand = ""
    @State private var last4 = ""
    @State private var region = ""
    @State private var amount = ""
    @State private var platformID: UUID?
    @State private var added = 0

    private var canAdd: Bool { !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && InputFormat.validAmount(amount) && (kind != .card || last4.isEmpty || (last4.count == 4 && last4.allSatisfy(\.isASCII) && last4.allSatisfy(\.isNumber))) }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            ScrollView(.horizontal) {
                HStack(spacing: 8) {
                    ForEach(EntityKind.allCases) { item in
                        Button {
                            withAnimation(AtlasMotion.quick) {
                                kind = item
                                clearFields()
                            }
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: item.symbol)
                                    .font(.system(size: 12, weight: .semibold))
                                Text(item.title)
                                    .font(.system(size: 13.5, weight: .medium))
                            }
                            .foregroundStyle(kind == item ? Color.white : AtlasColor.secondary)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 9)
                            .background(kind == item ? AtlasColor.tint : AtlasColor.fill, in: Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.vertical, 2)
            }
            .scrollIndicators(.hidden)

            GuideField(title: "名称", placeholder: namePlaceholder, text: $name)

            switch kind {
            case .card:
                GuideField(title: "卡组织", placeholder: "Visa / Mastercard / 银联", text: $brand)
                GuideField(title: "后四位", placeholder: "1234", text: $last4, keyboard: .numberPad)
            case .server:
                GuideField(title: "区域", placeholder: "🇯🇵 东京", text: $region)
                platformPicker
            case .subscription:
                GuideField(title: "金额", placeholder: "20.00", text: $amount, keyboard: .decimalPad)
                platformPicker
            case .domain:
                platformPicker
            }

            Button(action: add) {
                Text("加入资产")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(canAdd ? .white : AtlasColor.tertiary)
                    .frame(maxWidth: .infinity)
                    .frame(height: 48)
                    .background(
                        canAdd ? AtlasColor.tint : AtlasColor.fill,
                        in: RoundedRectangle(cornerRadius: 15, style: .continuous)
                    )
            }
            .buttonStyle(.plain)
            .disabled(!canAdd)

            GuideBar(count: added, unit: "资产", onAdd: {}, onNext: onNext)
        }
    }

    private var namePlaceholder: String {
        switch kind {
        case .card: return "招行 Visa"
        case .server: return "AWS 光帆 东京"
        case .subscription: return "Claude Pro"
        case .domain: return "example.com"
        }
    }

    @ViewBuilder
    private var platformPicker: some View {
        if !store.platforms.isEmpty {
            VStack(alignment: .leading, spacing: 6) {
                Text("关联平台")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(AtlasColor.secondary)
                ScrollView(.horizontal) {
                    HStack(spacing: 8) {
                        ForEach(store.platforms) { item in
                            Button {
                                withAnimation(AtlasMotion.quick) {
                                    platformID = platformID == item.id ? nil : item.id
                                }
                            } label: {
                                HStack(spacing: 6) {
                                    PlatformTile(platform: item, size: 20)
                                    Text(item.name)
                                        .font(.system(size: 12.5))
                                        .foregroundStyle(AtlasColor.label)
                                        .lineLimit(1)
                                }
                                .padding(.horizontal, 10)
                                .frame(height: 36)
                                .background(
                                    platformID == item.id ? AtlasColor.tint.opacity(0.16) : AtlasColor.fill,
                                    in: Capsule()
                                )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.vertical, 2)
                }
                .scrollIndicators(.hidden)
            }
        }
    }

    private func clearFields() {
        name = ""
        brand = ""
        last4 = ""
        region = ""
        amount = ""
        platformID = nil
    }

    private func add() {
        guard canAdd else { return }
        var asset = Entity(kind: kind)
        asset.name = name.trimmingCharacters(in: .whitespaces)
        asset.brand = brand
        asset.last4 = last4
        asset.region = region
        asset.amount = amount
        asset.platformID = platformID
        asset.expiryEnabled = false
        guard store.upsert(asset) else { return }
        withAnimation(AtlasMotion.bounce) {
            added += 1
            clearFields()
        }
    }
}

// MARK: - 第 5 步 收尾

private struct FinishStep: View {
    @EnvironmentObject private var store: Store
    let onDone: () -> Void
    let onBack: () -> Void

    private var looseAccounts: Int {
        store.accounts.filter { $0.identityIDs.isEmpty }.count
    }

    private var looseAssets: Int {
        store.assets.filter { $0.platformID == nil }.count
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(spacing: 0) {
                statRow("身份", store.identities.count, "person.fill", AtlasColor.tint)
                SheetDivider(inset: 52)
                statRow("平台", store.platforms.count, "square.grid.2x2.fill", AtlasColor.orange)
                SheetDivider(inset: 52)
                statRow("账户", store.accounts.count, "person.crop.circle.fill", AtlasColor.green)
                SheetDivider(inset: 52)
                statRow("资产", store.assets.count, "shippingbox.fill", AtlasColor.amber)
            }
            .atlasSurface()

            if looseAccounts + looseAssets > 0 {
                VStack(alignment: .leading, spacing: 8) {
                    Text("待完善")
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundStyle(AtlasColor.secondary)
                    if looseAccounts > 0 {
                        Text("\(looseAccounts) 个账户还没关联身份")
                            .font(.system(size: 13))
                            .foregroundStyle(AtlasColor.label)
                    }
                    if looseAssets > 0 {
                        Text("\(looseAssets) 个资产还没关联平台")
                            .font(.system(size: 13))
                            .foregroundStyle(AtlasColor.label)
                    }
                    Text("这些不影响用，之后在实体页点开补就行。")
                        .font(.system(size: 11.5))
                        .foregroundStyle(AtlasColor.tertiary)
                }
                .padding(16)
                .frame(maxWidth: .infinity, alignment: .leading)
                .atlasSurface()
            }

            Button(action: onDone) {
                Text("进入 Atlas")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 52)
                    .background(AtlasColor.tint, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            }
            .buttonStyle(.plain)

            Button(action: onBack) {
                Text("回去再补点资产")
                    .font(.system(size: 14))
                    .foregroundStyle(AtlasColor.secondary)
                    .frame(maxWidth: .infinity)
                    .frame(height: 44)
            }
            .buttonStyle(.plain)
        }
    }

    private func statRow(_ title: String, _ count: Int, _ symbol: String, _ color: Color) -> some View {
        HStack(spacing: 12) {
            Image(systemName: symbol)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(color)
                .frame(width: 32, height: 32)
                .background(color.opacity(0.15), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            Text(title)
                .font(.system(size: 14))
                .foregroundStyle(AtlasColor.label)
            Spacer(minLength: 0)
            Text("\(count)")
                .font(.system(size: 18, weight: .bold))
                .foregroundStyle(AtlasColor.label)
                .monospacedDigit()
        }
        .padding(.horizontal, 12)
        .frame(minHeight: 54)
    }
}
