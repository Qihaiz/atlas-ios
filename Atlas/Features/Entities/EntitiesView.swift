import SwiftUI

struct EntitiesView: View {
    @EnvironmentObject private var store: Store

    @State private var showAdd = false
    @State private var selectedIdentity: Identity?
    @State private var selectedEntity: EntityRef?

    private struct EntityRef: Identifiable {
        let id: UUID
    }

    private var summary: String {
        var parts = ["\(store.identities.count) 个身份", "\(store.entities.count) 个条目"]
        if store.warningCount > 0 { parts.append("\(store.warningCount) 个待处理") }
        return parts.joined(separator: " · ")
    }

    var body: some View {
        NavigationStack {
            ZStack(alignment: .top) {
                AtlasColor.bg.ignoresSafeArea()

                ScrollView {
                    VStack(alignment: .leading, spacing: 20) {
                        header
                            .padding(.horizontal, AtlasSpace.gutter)
                            .padding(.top, 6)

                        identitiesSection.staggerIn(0)

                        ForEach(Array(EntityKind.allCases.enumerated()), id: \.element.id) { index, kind in
                            let items = store.entities(of: kind)
                            if !items.isEmpty {
                                entitySection(kind, items)
                                    .staggerIn(index + 1)
                            }
                        }

                        if store.entities.isEmpty {
                            emptyState
                        }
                    }
                    .padding(.bottom, 130)
                }
                .scrollIndicators(.hidden)
            }
            .navigationTitle("实体")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showAdd = true
                    } label: {
                        Image(systemName: "plus")
                            .font(.system(size: 17, weight: .semibold))
                    }
                }
            }
        }
        .sheet(isPresented: $showAdd) {
            AddSheet()
        }
        .sheet(item: $selectedIdentity) { identity in
            IdentitySheet(identity: identity)
        }
        .sheet(item: $selectedEntity) { ref in
            EntityDetailSheet(entityID: ref.id)
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text("实体")
                .font(AtlasFont.display)
                .tracking(-0.7)
                .foregroundStyle(AtlasColor.label)
            Text(summary)
                .font(.system(size: 13))
                .foregroundStyle(AtlasColor.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var emptyState: some View {
        VStack(spacing: 12) {
            Image(systemName: "square.stack.3d.up")
                .font(.system(size: 30, weight: .light))
                .foregroundStyle(AtlasColor.tertiary)
            Text("还没有条目")
                .font(AtlasFont.cell)
                .foregroundStyle(AtlasColor.secondary)
            Button {
                showAdd = true
            } label: {
                Text("添加第一个")
                    .font(.system(size: 14, weight: .semibold))
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
            }
            .atlasGlass(cornerRadius: 999, tint: AtlasColor.tint)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 60)
    }

    private var identitiesSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            SheetHeader(title: "身份")
            SheetGroup {
                ForEach(Array(store.identities.enumerated()), id: \.element.id) { index, identity in
                    if index > 0 { SheetDivider(inset: 60) }
                    Button {
                        selectedIdentity = identity
                    } label: {
                        HStack(spacing: 12) {
                            IdentityBadge(identity: identity, size: 34)
                            VStack(alignment: .leading, spacing: 1) {
                                Text(identity.value)
                                    .font(AtlasFont.cell)
                                    .foregroundStyle(AtlasColor.label)
                                    .lineLimit(1)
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
                        .frame(minHeight: 54)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(RowButtonStyle())
                }
            }
        }
        .padding(.horizontal, AtlasSpace.gutter)
    }

    private func entitySection(_ kind: EntityKind, _ items: [Entity]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            SheetHeader(title: "\(kind.title) · \(items.count)")
            SheetGroup {
                ForEach(Array(items.enumerated()), id: \.element.id) { index, entity in
                    if index > 0 { SheetDivider(inset: 60) }
                    Button {
                        selectedEntity = EntityRef(id: entity.id)
                    } label: {
                        HStack(spacing: 12) {
                            badge(for: entity)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(entity.name)
                                    .font(AtlasFont.cell)
                                    .foregroundStyle(AtlasColor.label)
                                    .lineLimit(1)
                                if !entity.subtitle.isEmpty {
                                    Text(entity.subtitle)
                                        .font(.system(size: 12.5))
                                        .foregroundStyle(AtlasColor.secondary)
                                        .lineLimit(1)
                                }
                            }
                            Spacer(minLength: 6)
                            if kind.hasExpiry {
                                StatusBadge(state: entity.expiryState)
                            }
                            Image(systemName: "chevron.right")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(AtlasColor.tertiary)
                        }
                        .padding(.horizontal, 14)
                        .frame(minHeight: 58)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(RowButtonStyle())
                }
            }
        }
        .padding(.horizontal, AtlasSpace.gutter)
    }

    @ViewBuilder
    private func badge(for entity: Entity) -> some View {
        if entity.kind == .server, let flag = entity.region.split(separator: " ").first {
            ZStack {
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .fill(AtlasColor.surface2)
                Text(String(flag)).font(.system(size: 18))
            }
            .frame(width: 34, height: 34)
        } else {
            EntityBadge(kind: entity.kind, size: 34)
        }
    }
}
