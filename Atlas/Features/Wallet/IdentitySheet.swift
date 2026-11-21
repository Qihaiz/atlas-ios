import SwiftUI
import UIKit

/// 身份详情（对应图四）：卡 + 号码/地址（可复制）+ 绑定的网站 + 编辑/删除
struct IdentitySheet: View {
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss

    let identity: Identity

    @State private var showEdit = false
    @State private var confirmDelete = false
    @State private var selectedApp: LinkedApp?
    @State private var copied = false
    @State private var toastText: String?

    private var current: Identity {
        store.identities.first { $0.id == identity.id } ?? identity
    }

    private var boundApps: [LinkedApp] {
        current.linked.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                AtlasColor.bg.ignoresSafeArea()

                ScrollView {
                    VStack(spacing: 22) {
                        IdentityCardView(identity: current, width: 300, focused: true)
                            .padding(.top, 6)
                            .staggerIn(0)

                        section("号码 / 地址") {
                            CopyableValueRow(
                                title: current.kind == .email ? "邮箱" : "号码",
                                value: current.value,
                                copied: $copied
                            ) {
                                UIPasteboard.general.string = current.value
                                copied = true
                                flashToast($toastText, "已复制")
                                Task {
                                    try? await Task.sleep(nanoseconds: 1_400_000_000)
                                    copied = false
                                }
                            }
                        }
                        .staggerIn(1)

                        section("绑定的网站 · \(boundApps.count)") {
                            if boundApps.isEmpty {
                                Text("还没有记录")
                                    .font(AtlasFont.cell)
                                    .foregroundStyle(AtlasColor.secondary)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .padding(.horizontal, 16)
                                    .frame(height: 54)
                            } else {
                                ForEach(Array(boundApps.enumerated()), id: \.element.id) { index, app in
                                    if index > 0 { SheetDivider(inset: 68) }
                                    Button {
                                        selectedApp = app
                                    } label: {
                                        HStack(spacing: 13) {
                                            AppTile(app: app, size: 40)
                                            Text(app.name)
                                                .font(AtlasFont.cell)
                                                .foregroundStyle(AtlasColor.label)
                                            Spacer(minLength: 8)
                                            IdentityDots(identities: store.identities(boundTo: app.name))
                                            Image(systemName: "chevron.right")
                                                .font(.system(size: 13, weight: .semibold))
                                                .foregroundStyle(AtlasColor.tertiary)
                                        }
                                        .padding(.horizontal, 16)
                                        .frame(minHeight: 58)
                                        .contentShape(Rectangle())
                                    }
                                    .buttonStyle(RowButtonStyle())
                                }
                            }
                        }
                        .staggerIn(2)

                        SheetGroup {
                            ValueRow(title: "编辑", tint: AtlasColor.tint) {
                                showEdit = true
                            }
                            SheetDivider()
                            ValueRow(title: "删除", tint: AtlasColor.danger) {
                                confirmDelete = true
                            }
                        }
                        .staggerIn(3)

                        Text("删除后，它绑定的网站不会被删除，只是少了这条绑定。")
                            .font(.system(size: 12.5))
                            .foregroundStyle(AtlasColor.tertiary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, 4)
                            .staggerIn(4)
                    }
                    .padding(.horizontal, 20)
                    .padding(.bottom, 44)
                }
                .scrollIndicators(.hidden)
            }
            .navigationTitle(current.label.isEmpty ? "身份" : current.label)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    SheetDoneButton(title: "完成") { dismiss() }
                }
            }
            .overlay { ToastBanner(text: toastText) }
            .sheet(isPresented: $showEdit) {
                IdentityEditSheet(identity: current)
            }
            .sheet(item: $selectedApp) { app in
                AppDetailSheet(app: app, owner: current.label)
            }
            .confirmationDialog(
                "删除 \(current.value)？",
                isPresented: $confirmDelete,
                titleVisibility: .visible
            ) {
                Button("删除", role: .destructive) {
                    withAnimation(AtlasMotion.smooth) {
                        store.deleteIdentity(current)
                    }
                    dismiss()
                }
                Button("取消", role: .cancel) {}
            } message: {
                Text("它绑定的 \(current.linked.count) 个网站不会被删除，只是少了这条绑定。")
            }
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(AtlasRadius.sheet)
        .presentationBackground(AtlasColor.bg)
    }

    @ViewBuilder
    private func section<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            SheetHeader(title: title)
            SheetGroup { content() }
        }
    }
}

