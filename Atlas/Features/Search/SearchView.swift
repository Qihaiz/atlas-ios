import SwiftUI

struct SearchView: View {
    @EnvironmentObject private var store: Store

    @State private var query = ""
    @State private var showAdd = false
    @FocusState private var focused: Bool
    @State private var detailIdentity: Identity?
    @State private var detailAccount: AccountRef?
    @State private var detailPlatform: PlatformRef?
    @State private var detailAsset: AssetRef?

    private struct AccountRef: Identifiable { let id: UUID }
    private struct PlatformRef: Identifiable { let id: UUID }
    private struct AssetRef: Identifiable { let id: UUID }

    private var results: Store.SearchResults { store.search(query) }


    private var trimmedQuery: String { query.trimmingCharacters(in: .whitespaces) }

    var body: some View {
        ZStack(alignment: .top) {
            AtlasBackdrop()

            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    HStack {
                    Text("搜索")
                        .font(AtlasFont.display)
                        .tracking(-0.7)
                        .foregroundStyle(AtlasColor.label)
                        .padding(.top, 6)
                        Spacer()
                        AddRecordButton { focused = false; showAdd = true }
                    }

                    searchField

                    if trimmedQuery.isEmpty {
                        placeholder
                    } else if results.isEmpty {
                        noResults
                    } else {
                        resultSections
                    }
                }
                .padding(.horizontal, AtlasSpace.gutter)
                .padding(.bottom, 140)
            }
            .scrollIndicators(.hidden)
            .scrollDismissesKeyboard(.interactively)
        }

        .sheet(isPresented: $showAdd) { AddSheet(initialText: trimmedQuery) }
        .sheet(item: $detailIdentity) { IdentitySheet(identity: $0) }
        .sheet(item: $detailAccount) { AccountDetailSheet(accountID: $0.id) }
        .sheet(item: $detailPlatform) { PlatformDetailSheet(platformID: $0.id) }
        .sheet(item: $detailAsset) { EntityDetailSheet(entityID: $0.id) }
    }

    private var searchField: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(AtlasColor.secondary)

            TextField("平台、账户、邮箱、卡片…", text: $query)
                .accessibilityIdentifier("atlas.search.field")
                .font(AtlasFont.cell)
                .foregroundStyle(AtlasColor.label)
                .focused($focused)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
                .submitLabel(.search)
                .onSubmit { focused = false }

            if !query.isEmpty {
                Button {
                    withAnimation(AtlasMotion.quick) { query = "" }
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.subheadline)
                        .foregroundStyle(AtlasColor.tertiary)
                }
                .buttonStyle(.plain)
                .frame(width: 44, height: 44)
                .accessibilityLabel("清除搜索")
                .transition(.scale.combined(with: .opacity))
            }
        }
        .padding(.horizontal, 14)
        .frame(minHeight: 46)
        .background(AtlasColor.surface2, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(Color.white.opacity(0.05), lineWidth: 0.5)
        }
        .animation(AtlasMotion.quick, value: query)
    }

    private var placeholder: some View {
        VStack(spacing: 10) {
            Image(systemName: "magnifyingglass")
                .font(.largeTitle.weight(.light))
                .foregroundStyle(AtlasColor.tertiary)
            Text("搜索")
                .font(.body.weight(.semibold))
                .foregroundStyle(AtlasColor.label)
            Text("输入平台名看它下面有哪些账户\n输入邮箱、号码或卡尾号，看它关联了什么")
                .font(.caption)
                .foregroundStyle(AtlasColor.secondary)
                .multilineTextAlignment(.center)
                .lineSpacing(3)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 150)
    }

    private var noResults: some View {
        VStack(spacing: 8) {
            Image(systemName: "questionmark.folder")
                .font(.largeTitle.weight(.light))
                .foregroundStyle(AtlasColor.tertiary)
            Text("没有找到「\(query)」")
                .font(AtlasFont.cell)
                .foregroundStyle(AtlasColor.secondary)
            Button("记录这条信息") { focused = false; showAdd = true }
                .buttonStyle(.borderedProminent).frame(minHeight: 44)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 120)
    }

    private var resultSections: some View {
        VStack(alignment: .leading, spacing: 18) {
            if !results.platforms.isEmpty {
                section("平台", results.platforms.count) {
                    ForEach(Array(results.platforms.enumerated()), id: \.element.id) { index, platform in
                        if index > 0 { SheetDivider(inset: 58) }
                        Button { detailPlatform = PlatformRef(id: platform.id) } label: {
                            HStack(spacing: 12) {
                                PlatformTile(platform: platform, size: 34)
                                VStack(alignment: .leading, spacing: 1) {
                                    highlight(platform.name).font(AtlasFont.cell)
                                    Text(platform.domain.isEmpty ? platform.category : platform.domain)
                                        .font(.caption)
                                        .foregroundStyle(AtlasColor.secondary)
                                }
                                Spacer(minLength: 6)
                                Text("\(store.accounts(ofPlatform: platform.id).count)")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(AtlasColor.secondary)
                            }
                            .padding(.horizontal, 14)
                            .frame(minHeight: 54)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(RowButtonStyle())
                        .accessibilityIdentifier("atlas.search.platformResult." + platform.id.uuidString)
                    }
                }
            }

            if !results.accounts.isEmpty {
                section("账户", results.accounts.count) {
                    ForEach(Array(results.accounts.enumerated()), id: \.element.id) { index, account in
                        if index > 0 { SheetDivider(inset: 58) }
                        Button { detailAccount = AccountRef(id: account.id) } label: {
                            HStack(spacing: 12) {
                                if let platform = store.platform(account.platformID) {
                                    PlatformTile(platform: platform, size: 34)
                                }
                                VStack(alignment: .leading, spacing: 1) {
                                    highlight(Mask.of(account.username.isEmpty ? "未命名账户" : account.username))
                                        .font(AtlasFont.cell)
                                    Text(store.platform(account.platformID)?.name ?? "")
                                        .font(.caption)
                                        .foregroundStyle(AtlasColor.secondary)
                                }
                                Spacer(minLength: 6)
                                IdentityDots(identities: store.identities(ofAccount: account))
                            }
                            .padding(.horizontal, 14)
                            .frame(minHeight: 54)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(RowButtonStyle())
                        .accessibilityIdentifier("atlas.search.accountResult." + account.id.uuidString)
                    }
                }
            }

            if !results.assets.isEmpty {
                section("资产", results.assets.count) {
                    ForEach(Array(results.assets.enumerated()), id: \.element.id) { index, asset in
                        if index > 0 { SheetDivider(inset: 58) }
                        Button { detailAsset = AssetRef(id: asset.id) } label: {
                            HStack(spacing: 12) {
                                AssetIcon(asset: asset, size: 34)
                                VStack(alignment: .leading, spacing: 1) {
                                    highlight(asset.name).font(AtlasFont.cell)
                                    Text(asset.subtitle)
                                        .font(.caption)
                                        .foregroundStyle(AtlasColor.secondary)
                                        .lineLimit(1)
                                }
                                Spacer(minLength: 6)
                                StatusBadge(state: asset.expiryState)
                            }
                            .padding(.horizontal, 14)
                            .frame(minHeight: 54)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(RowButtonStyle())
                        .accessibilityIdentifier("atlas.search.assetResult." + asset.id.uuidString)
                    }
                }
            }

            if !results.identities.isEmpty {
                section("联系方式", results.identities.count) {
                    ForEach(Array(results.identities.enumerated()), id: \.element.id) { index, identity in
                        if index > 0 { SheetDivider(inset: 58) }
                        Button { detailIdentity = identity } label: {
                            HStack(spacing: 12) {
                                IdentityBadge(identity: identity, size: 34)
                                VStack(alignment: .leading, spacing: 1) {
                                    highlight(Mask.of(identity.value)).font(AtlasFont.cell)
                                    Text("\(identity.label) · \(store.accounts(ofIdentity: identity.id).count) 个账户")
                                        .font(.caption)
                                        .foregroundStyle(AtlasColor.secondary)
                                }
                                Spacer(minLength: 6)
                            }
                            .padding(.horizontal, 14)
                            .frame(minHeight: 54)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(RowButtonStyle())
                        .accessibilityIdentifier("atlas.search.identityResult." + identity.id.uuidString)
                    }
                }
            }
        }
    }

    private func section<Content: View>(
        _ title: String,
        _ count: Int,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            SheetHeader(title: "\(title) · \(count)")
            SheetGroup { content() }
        }
        .transition(.opacity.combined(with: .move(edge: .top)))
    }

    private func highlight(_ text: String) -> Text {
        let trimmed = query.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else {
            return Text(text).foregroundColor(AtlasColor.label)
        }
        var attributed = AttributedString(text)
        attributed.foregroundColor = AtlasColor.label
        if let range = attributed.range(of: trimmed, options: .caseInsensitive) {
            attributed[range].foregroundColor = AtlasColor.tint
            attributed[range].inlinePresentationIntent = .stronglyEmphasized
        }
        return Text(attributed)
    }
}


