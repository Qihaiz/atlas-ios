import SwiftUI

struct SearchView: View {
    @EnvironmentObject private var store: Store

    @State private var query = ""
    @FocusState private var focused: Bool
    @State private var selectedIdentity: Identity?
    @State private var selectedEntity: EntityRef?
    @State private var selectedApp: LinkedApp?
    @State private var appOwner = ""

    private struct EntityRef: Identifiable { let id: UUID }

    private var results: Store.SearchResults {
        store.search(query)
    }

    var body: some View {
        ZStack(alignment: .top) {
            AtlasColor.bg.ignoresSafeArea()

            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text("搜索")
                        .font(AtlasFont.display)
                        .tracking(-0.7)
                        .foregroundStyle(AtlasColor.label)
                        .padding(.top, 6)

                    searchField

                    if query.trimmingCharacters(in: .whitespaces).isEmpty {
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
        }
        .sheet(item: $selectedIdentity) { IdentitySheet(identity: $0) }
        .sheet(item: $selectedEntity) { EntityDetailSheet(entityID: $0.id) }
        .sheet(item: $selectedApp) { AppDetailSheet(app: $0, owner: appOwner) }
    }

    private var searchField: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(AtlasColor.secondary)

            TextField("网站、邮箱、手机号、卡片…", text: $query)
                .font(AtlasFont.cell)
                .foregroundStyle(AtlasColor.label)
                .focused($focused)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
                .submitLabel(.search)

            if !query.isEmpty {
                Button {
                    withAnimation(AtlasMotion.quick) { query = "" }
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 15))
                        .foregroundStyle(AtlasColor.tertiary)
                }
                .buttonStyle(.plain)
                .transition(.scale.combined(with: .opacity))
            }
        }
        .padding(.horizontal, 14)
        .frame(height: 46)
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
                .font(.system(size: 34, weight: .light))
                .foregroundStyle(AtlasColor.tertiary)
            Text("搜索")
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(AtlasColor.label)
            Text("输入网站名看它用的哪个邮箱\n输入邮箱、号码或卡片尾号，看它关联了什么")
                .font(.system(size: 13))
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
                .font(.system(size: 30, weight: .light))
                .foregroundStyle(AtlasColor.tertiary)
            Text("没有找到「\(query)」")
                .font(AtlasFont.cell)
                .foregroundStyle(AtlasColor.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 120)
    }

    private var resultSections: some View {
        VStack(alignment: .leading, spacing: 18) {
            if !results.apps.isEmpty {
                section("网站与 App", count: results.apps.count) {
                    ForEach(Array(results.apps.enumerated()), id: \.element.id) { index, node in
                        if index > 0 { SheetDivider(inset: 60) }
                        Button {
                            appOwner = node.identities.first?.label ?? ""
                            selectedApp = LinkedApp(
                                name: node.name,
                                domain: node.domain,
                                hex: node.hex,
                                category: node.category
                            )
                        } label: {
                            HStack(spacing: 12) {
                                AppTile(name: node.name, domain: node.domain, hex: node.hex, size: 34)
                                VStack(alignment: .leading, spacing: 1) {
                                    highlight(node.name)
                                        .font(AtlasFont.cell)
                                    Text(node.identities.map(\.label).joined(separator: "、"))
                                        .font(.system(size: 12.5))
                                        .foregroundStyle(AtlasColor.secondary)
                                        .lineLimit(1)
                                }
                                Spacer(minLength: 8)
                                IdentityDots(identities: node.identities)
                            }
                            .padding(.horizontal, 14)
                            .frame(minHeight: 56)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(RowButtonStyle())
                    }
                }
            }

            if !results.identities.isEmpty {
                section("邮箱与手机号", count: results.identities.count) {
                    ForEach(Array(results.identities.enumerated()), id: \.element.id) { index, identity in
                        if index > 0 { SheetDivider(inset: 60) }
                        Button {
                            selectedIdentity = identity
                        } label: {
                            HStack(spacing: 12) {
                                IdentityBadge(identity: identity, size: 34)
                                VStack(alignment: .leading, spacing: 1) {
                                    highlight(identity.value)
                                        .font(AtlasFont.cell)
                                    Text("\(identity.label) · \(identity.linked.count) 个网站")
                                        .font(.system(size: 12.5))
                                        .foregroundStyle(AtlasColor.secondary)
                                }
                                Spacer(minLength: 8)
                                Image(systemName: "chevron.right")
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundStyle(AtlasColor.tertiary)
                            }
                            .padding(.horizontal, 14)
                            .frame(minHeight: 56)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(RowButtonStyle())
                    }
                }
            }

            if !results.entities.isEmpty {
                section("资产", count: results.entities.count) {
                    ForEach(Array(results.entities.enumerated()), id: \.element.id) { index, entity in
                        if index > 0 { SheetDivider(inset: 60) }
                        Button {
                            selectedEntity = EntityRef(id: entity.id)
                        } label: {
                            HStack(spacing: 12) {
                                EntityBadge(kind: entity.kind, size: 34)
                                VStack(alignment: .leading, spacing: 1) {
                                    highlight(entity.name)
                                        .font(AtlasFont.cell)
                                    Text(entity.subtitle)
                                        .font(.system(size: 12.5))
                                        .foregroundStyle(AtlasColor.secondary)
                                        .lineLimit(1)
                                }
                                Spacer(minLength: 8)
                                StatusBadge(state: entity.expiryState)
                            }
                            .padding(.horizontal, 14)
                            .frame(minHeight: 56)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(RowButtonStyle())
                    }
                }
            }
        }
    }

    private func section<Content: View>(
        _ title: String,
        count: Int,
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
