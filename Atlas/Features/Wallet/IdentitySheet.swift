import SwiftUI
import UIKit

struct IdentitySheet: View {
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss

    let identity: Identity

    @State private var showEdit = false
    @State private var confirmDelete = false
    @State private var selectedAccount: AccountRef?
    @State private var copied = false
    @State private var toastText: String?

    private struct AccountRef: Identifiable { let id: UUID }

    private var current: Identity {
        store.identities.first { $0.id == identity.id } ?? identity
    }

    private var boundAccounts: [Account] {
        store.accounts(ofIdentity: current.id).sorted {
            (store.platform($0.platformID)?.name ?? "")
                .localizedStandardCompare(store.platform($1.platformID)?.name ?? "") == .orderedAscending
        }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                AtlasBackdrop()

                ScrollView {
                    VStack(spacing: 20) {
                        IdentityCardView(identity: current, width: 288, focused: true)
                            .padding(.top, 6)
                            .staggerIn(0)

                        section("号码 / 地址") {
                            CopyableValueRow(
                                title: current.kind == .email ? "邮箱" : "号码",
                                value: Mask.of(current.value),
                                copied: $copied
                            ) {
                                SecureClipboard.copy(current.value)
                                copied = true
                                flashToast($toastText, "已复制")
                                Task {
                                    try? await Task.sleep(nanoseconds: 1_400_000_000)
                                    copied = false
                                }
                            }
                        }
                        .staggerIn(1)

                        section("关联的账户 · \(boundAccounts.count)") {
                            if boundAccounts.isEmpty {
                                Text("还没有账户")
                                    .font(AtlasFont.cell)
                                    .foregroundStyle(AtlasColor.secondary)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .padding(.horizontal, 16)
                                    .frame(height: 52)
                            } else {
                                ForEach(Array(boundAccounts.enumerated()), id: \.element.id) { index, account in
                                    if index > 0 { SheetDivider(inset: 62) }
                                    Button {
                                        selectedAccount = AccountRef(id: account.id)
                                    } label: {
                                        HStack(spacing: 12) {
                                            if let platform = store.platform(account.platformID) {
                                                PlatformTile(platform: platform, size: 36)
                                            }
                                            VStack(alignment: .leading, spacing: 1) {
                                                Text(store.platform(account.platformID)?.name ?? "未知平台")
                                                    .font(AtlasFont.cell)
                                                    .foregroundStyle(AtlasColor.label)
                                                Text(Mask.of(account.username.isEmpty ? account.loginMethod.title : account.username))
                                                    .font(.caption)
                                                    .foregroundStyle(AtlasColor.secondary)
                                                    .lineLimit(1)
                                            }
                                            Spacer(minLength: 8)
                                            Image(systemName: account.loginMethod.symbol)
                                                .font(.caption2.weight(.semibold))
                                                .foregroundStyle(AtlasColor.tertiary)
                                            Image(systemName: "chevron.right")
                                                .font(.caption2.weight(.semibold))
                                                .foregroundStyle(AtlasColor.tertiary)
                                        }
                                        .padding(.horizontal, 16)
                                        .frame(minHeight: 56)
                                        .contentShape(Rectangle())
                                    }
                                    .buttonStyle(RowButtonStyle())
                                }
                            }
                        }
                        .staggerIn(2)

                        RecordNotes(text: current.note)

                        SheetGroup {
                            ValueRow(title: "编辑", tint: AtlasColor.tint) { showEdit = true }
                            SheetDivider()
                            ValueRow(title: "删除", tint: AtlasColor.danger) { confirmDelete = true }
                        }
                        .staggerIn(3)

                        Text("删除后，相关账户会保留，只解除与这条联系方式的关联。")
                            .font(.caption)
                            .foregroundStyle(AtlasColor.tertiary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, 4)
                            .staggerIn(4)
                    }
                    .padding(.horizontal, 18)
                    .padding(.bottom, 40)
                }
                .scrollIndicators(.hidden)
            }
            .navigationTitle(current.label.isEmpty ? current.kind.title : current.label)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    SheetDoneButton(title: "完成") { dismiss() }
                }
            }
            .overlay { ToastBanner(text: toastText) }
            .sheet(isPresented: $showEdit) {
                IdentityEditSheet(identity: current) { showEdit = false }
            }
            .sheet(item: $selectedAccount) { ref in
                AccountDetailSheet(accountID: ref.id)
            }
            .confirmationDialog(
                "删除 \(Mask.of(current.value))？",
                isPresented: $confirmDelete,
                titleVisibility: .visible
            ) {
                Button("删除", role: .destructive) {
                    if store.deleteIdentity(current) { dismiss() }
                }
                Button("取消", role: .cancel) {}
            } message: {
                Text("关联的 \(boundAccounts.count) 个账户会保留，只解除与这条联系方式的关联。")
            }
        }
        .storageFailureAlert()
        .undoFeedback()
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
