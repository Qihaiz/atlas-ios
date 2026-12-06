import SwiftUI

/// 平台库：248 个预置平台，可搜索、按分类筛、一键加进我的平台
struct PlatformLibraryView: View {
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss

    @State private var query = ""
    @State private var category = "全部"
    @State private var showCreate = false
    @State private var newName = ""
    @State private var newDomain = ""

    private var categories: [String] {
        ["全部"] + PlatformPreset.categories
    }

    private var filtered: [PlatformPreset] {
        let trimmed = query.trimmingCharacters(in: .whitespaces).lowercased()
        return PlatformPreset.all.filter { preset in
            if category != "全部", preset.category != category { return false }
            guard !trimmed.isEmpty else { return true }
            if preset.name.lowercased().contains(trimmed) { return true }
            if preset.domain.contains(trimmed) { return true }
            if Store.initials(preset.name).hasPrefix(trimmed) { return true }
            return false
        }
    }

    private func alreadyAdded(_ preset: PlatformPreset) -> Bool {
        store.platforms.contains {
            $0.domain.lowercased() == preset.domain.lowercased()
                || $0.name.lowercased() == preset.name.lowercased()
        }
    }

    var body: some View {
        NavigationStack {
            ZStack(alignment: .top) {
                AtlasBackdrop()

                VStack(spacing: 12) {
                    searchField
                        .padding(.horizontal, 18)

                    ScrollView(.horizontal) {
                        HStack(spacing: 8) {
                            ForEach(categories, id: \.self) { item in
                                Button {
                                    withAnimation(AtlasMotion.quick) { category = item }
                                } label: {
                                    Text(item)
                                        .font(.system(size: 13, weight: item == category ? .semibold : .regular))
                                        .foregroundStyle(item == category ? .black : AtlasColor.label)
                                        .padding(.horizontal, 12)
                                        .padding(.vertical, 6)
                                        .background(
                                            item == category ? Color.white : AtlasColor.surface2,
                                            in: Capsule()
                                        )
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.horizontal, 18)
                    }
                    .scrollIndicators(.hidden)

                    ScrollView {
                        LazyVStack(spacing: 0) {
                            ForEach(Array(filtered.enumerated()), id: \.element.id) { index, preset in
                                if index > 0 { SheetDivider(inset: 62) }
                                row(preset)
                            }
                        }
                        .padding(.horizontal, 18)
                        .padding(.bottom, 40)
                    }
                    .scrollIndicators(.hidden)
                }
            }
            .navigationTitle("平台库 · \(PlatformPreset.all.count)")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("关闭") { dismiss() }
                        .foregroundStyle(AtlasColor.secondary)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button {
                        newName = ""
                        newDomain = ""
                        showCreate = true
                    } label: {
                        Image(systemName: "plus")
                    }
                }
            }
            .sheet(isPresented: $showCreate) {
                createSheet
            }
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(AtlasRadius.sheet)
        .presentationBackground(AtlasColor.bg)
    }

    private var searchField: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(AtlasColor.secondary)
            TextField("搜平台名或域名", text: $query)
                .font(AtlasFont.cell)
                .foregroundStyle(AtlasColor.label)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
            if !query.isEmpty {
                Button { query = "" } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(AtlasColor.tertiary)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 14)
        .frame(height: 42)
        .background(AtlasColor.surface2, in: RoundedRectangle(cornerRadius: 13, style: .continuous))
    }

    private func row(_ preset: PlatformPreset) -> some View {
        let added = alreadyAdded(preset)
        return Button {
            guard !added else { return }
            withAnimation(AtlasMotion.smooth) {
                store.upsert(Platform(from: preset))
            }
        } label: {
            HStack(spacing: 12) {
                PlatformTile(
                    platform: Platform(name: preset.name, domain: preset.domain, category: preset.category, hex: preset.hex),
                    size: 38
                )

                VStack(alignment: .leading, spacing: 1) {
                    Text(preset.name)
                        .font(AtlasFont.cell)
                        .foregroundStyle(AtlasColor.label)
                    Text(preset.domain)
                        .font(.system(size: 12.5))
                        .foregroundStyle(AtlasColor.secondary)
                }

                Spacer(minLength: 8)

                if added {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 18))
                        .foregroundStyle(AtlasColor.green)
                } else {
                    Image(systemName: "plus.circle")
                        .font(.system(size: 18))
                        .foregroundStyle(AtlasColor.tertiary)
                }
            }
            .padding(.vertical, 8)
            .contentShape(Rectangle())
        }
        .buttonStyle(RowButtonStyle())
    }

    private var createSheet: some View {
        NavigationStack {
            ZStack {
                AtlasBackdrop()
                ScrollView {
                    VStack(spacing: 20) {
                        VStack(spacing: 10) {
                            PlatformTile(
                                platform: Platform(
                                    name: newName.isEmpty ? "?" : newName,
                                    domain: newDomain,
                                    hex: PlatformPreset.match(domain: newDomain)?.hex ?? 0x8E8E93
                                ),
                                size: 76
                            )
                            Text(newName.isEmpty ? "新平台" : newName)
                                .font(AtlasFont.h2)
                                .foregroundStyle(newName.isEmpty ? AtlasColor.tertiary : AtlasColor.label)
                        }
                        .padding(.top, 8)

                        SheetGroup {
                            EditField(label: "名称", text: $newName, placeholder: "平台名称")
                            SheetDivider()
                            EditField(
                                label: "域名",
                                text: $newDomain,
                                placeholder: "example.com（用于取图标）",
                                keyboard: .URL,
                                autocapitalize: .never
                            )
                        }
                    }
                    .padding(.horizontal, 18)
                    .padding(.bottom, 30)
                }
            }
            .navigationTitle("新建平台")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { showCreate = false }
                        .foregroundStyle(AtlasColor.secondary)
                }
                ToolbarItem(placement: .confirmationAction) {
                    SheetDoneButton(title: "保存") {
                        let preset = PlatformPreset.match(domain: newDomain) ?? PlatformPreset.match(name: newName)
                        guard store.upsert(
                            Platform(
                                name: newName.isEmpty ? (preset?.name ?? "未命名") : newName,
                                domain: newDomain,
                                category: preset?.category ?? "其他",
                                hex: preset?.hex ?? 0x8E8E93
                            )
                        ) else { return }
                        showCreate = false
                    }
                    .disabled(newName.trimmingCharacters(in: .whitespaces).isEmpty && newDomain.isEmpty)
                }
            }
        }
        .storageFailureAlert()
        .presentationDetents([.medium])
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(AtlasRadius.sheet)
        .presentationBackground(AtlasColor.bg)
    }
}
