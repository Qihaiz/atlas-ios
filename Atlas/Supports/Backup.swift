import PhotosUI
import SwiftUI
import UniformTypeIdentifiers

/// 备份文件（.json），用于导出 / 导入
struct BackupDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.json, .commaSeparatedText] }

    var data: Data

    init(data: Data = Data()) {
        self.data = data
    }

    init(configuration: ReadConfiguration) throws {
        data = configuration.file.regularFileContents ?? Data()
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}

struct SettingsSheet: View {
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss

    @State private var showExporter = false
    @State private var pickingFolder = false
    @State private var exportCSV = false
    @State private var pendingPassword: (String, PasswordAction)?
    @State private var passwordSheet: PasswordAction?
    @State private var processing = false
    @State private var pickedFolder: URL?
    @State private var showDisable = false
    @ObservedObject private var cloud = CloudBackup.shared
    private enum PasswordAction: String, Identifiable { case export, restore, cloud; var id: String { rawValue } }
    @State private var showImporter = false
    @State private var document = BackupDocument()
    @State private var toast: String?
    @State private var confirmImport = false
    @State private var pendingData: Data?
    @AppStorage("atlas.requireUnlock") private var requireUnlock = false
    @AppStorage("atlas.mask") private var maskOn = false
    @ObservedObject private var appearance = Appearance.shared
    @State private var photoItem: PhotosPickerItem?
    @State private var pickingBackdrop = false

    var body: some View {
        NavigationStack {
            ZStack {
                AtlasBackdrop()

                ScrollView {
                    VStack(spacing: 20) {
                        backupHeader.staggerIn(0)

                        VStack(alignment: .leading, spacing: 8) {
                            SheetHeader(title: "备份")
                            SheetGroup {
                                ValueRow(title: "导出加密备份", tint: AtlasColor.tint) {
                                    guard !store.storageBlocked else { flashToast($toast, "原账本不可读取，请先恢复"); return }
                                    passwordSheet = .export
                                }
                                SheetDivider()
                                ValueRow(title: cloud.enabled ? "更换自动备份位置" : "开启自动备份", tint: AtlasColor.tint) {
                                    pickingFolder = true
                                    showImporter = true
                                }
                                if cloud.enabled {
                                    SheetDivider()
                                    ValueRow(title: "立即备份", value: cloud.busy ? "处理中" : "", tint: AtlasColor.tint) {
                                        if let data = store.exportData(), !store.isEmpty { cloud.schedule(data, immediate: true) }
                                        else { flashToast($toast, "暂无可备份的有效数据") }
                                    }
                                    SheetDivider()
                                    ValueRow(title: "关闭自动备份", tint: AtlasColor.danger) { showDisable = true }
                                }
                                SheetDivider()
                                ValueRow(title: "导入备份", tint: AtlasColor.tint) {
                                    pickingFolder = false
                                    showImporter = true
                                }
                                SheetDivider()
                                ValueRow(title: "导出 CSV（明文，不含密码）", tint: AtlasColor.tint) {
                                    Task {
                                        guard await Biometrics.authenticate("导出个人资料") else { return }
                                        if let data = store.csvData(), !store.storageBlocked {
                                            document = BackupDocument(data: data)
                                            exportCSV = true
                                            showExporter = true
                                        }
                                    }
                                }
                            }
                            Text(cloud.status + (cloud.folderName.isEmpty ? "" : " · " + cloud.folderName))
                                .font(.caption).foregroundStyle(AtlasColor.secondary).frame(maxWidth: .infinity, alignment: .leading)
                            Text("选 iCloud Drive 中的文件夹即可跨设备恢复。备份以密码加密，每次写入独立文件，不会覆盖另一台设备的数据。它不是实时双向同步。")
                                .font(.caption).foregroundStyle(AtlasColor.tertiary)
                        }
                        .staggerIn(1)

                        VStack(alignment: .leading, spacing: 8) {
                            SheetHeader(title: "安全")
                            SheetGroup {
                                ToggleRow(title: "启动时要求身份验证", isOn: Binding(get: { requireUnlock }, set: { value in
                                    Task {
                                        guard await Biometrics.authenticate(value ? "开启 Atlas 应用锁" : "关闭 Atlas 应用锁") else { return }
                                        requireUnlock = value
                                    }
                                }))
                                SheetDivider()
                                ToggleRow(title: "打码显示", isOn: $maskOn)
                            }
                            Text("打码只影响显示：邮箱变 a•••@g•••，号码只留后四位，数据本身不变。")
                                .font(.system(size: 11.5))
                                .foregroundStyle(AtlasColor.tertiary)
                                .padding(.horizontal, 4)
                        }
                        .staggerIn(2)

                        VStack(alignment: .leading, spacing: 8) {
                            SheetHeader(title: "外观")
                            SheetGroup {
                                ValueRow(
                                    title: appearance.backdrop == .image ? "更换背景图" : "选择背景图",
                                    tint: AtlasColor.tint
                                ) {
                                    pickingBackdrop = true
                                }
                                if appearance.image != nil {
                                    SheetDivider()
                                    ValueRow(title: "恢复纯黑", tint: AtlasColor.danger) {
                                        appearance.clear()
                                        flashToast($toast, "已恢复纯黑")
                                    }
                                }
                            }
                            Text("照片只存在本机；铺满时会自动压暗，保证文字看得清。")
                                .font(.system(size: 11.5))
                                .foregroundStyle(AtlasColor.tertiary)
                                .padding(.horizontal, 4)
                        }
                        .staggerIn(2)

                        VStack(alignment: .leading, spacing: 8) {
                            SheetHeader(title: "关于")
                            SheetGroup {
                                ValueRow(title: "版本", value: appVersion)
                                SheetDivider()
                                ValueRow(title: "构建", value: buildStamp)
                                SheetDivider()
                                ValueRow(title: "数据位置", value: "本机 · App 沙盒")
                                SheetDivider()
                                ValueRow(title: "自动备份", value: cloud.enabled ? "已开启" : "未开启")
                            }
                        }
                        .staggerIn(2)

                        Text("本机账本已加密；换机或重装前，请确认已保存可移植备份，并牢记备份密码。")
                            .font(.system(size: 12.5))
                            .foregroundStyle(AtlasColor.tertiary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, 4)
                            .staggerIn(3)
                    }
                    .padding(.horizontal, 18)
                    .padding(.bottom, 40)
                }
                .scrollIndicators(.hidden)
            }
            .navigationTitle("设置")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    SheetDoneButton(title: "完成") { dismiss() }
                }
            }
            .overlay { ToastBanner(text: toast) }
            .photosPicker(isPresented: $pickingBackdrop, selection: $photoItem, matching: .images)
            .onChange(of: photoItem) { _, item in
                guard let item else { return }
                Task {
                    if let data = try? await item.loadTransferable(type: Data.self) {
                        let success = appearance.setImage(data: data)
                        flashToast($toast, success ? "背景已更换" : "背景写入失败")
                    } else {
                        flashToast($toast, "这张图读不出来")
                    }
                    photoItem = nil
                }
            }
            .fileExporter(
                isPresented: $showExporter,
                document: document,
                contentType: exportCSV ? .commaSeparatedText : .json,
                defaultFilename: (exportCSV ? "atlas-" : "atlas-backup-") + Self.stamp()
            ) { result in
                switch result {
                case .success:
                    if !exportCSV { store.markBackupSucceeded() }
                    flashToast($toast, exportCSV ? "CSV 已导出" : "备份已导出")
                case .failure: flashToast($toast, "导出失败")
                }
                document = BackupDocument()
            }
            .fileImporter(isPresented: $showImporter, allowedContentTypes: pickingFolder ? [.folder] : [.json]) { result in
                switch result {
                case .success(let url):
                    if pickingFolder { pickedFolder = url; passwordSheet = .cloud; return }
                    let access = url.startAccessingSecurityScopedResource()
                    defer { if access { url.stopAccessingSecurityScopedResource() } }
                    if let size = try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize, size > PortableBackup.maxBytes { flashToast($toast, "备份文件过大"); return }
                    if let data = try? Data(contentsOf: url), data.count <= PortableBackup.maxBytes {
                        pendingData = data
                        if PortableBackup.isEncrypted(data) { passwordSheet = .restore }
                        else { validateImport(data) }
                    } else {
                        flashToast($toast, "文件读不出来")
                    }
                case .failure:
                    flashToast($toast, "选择文件失败")
                }
            }
            .confirmationDialog("导入会覆盖当前数据", isPresented: $confirmImport, titleVisibility: .visible) {
                Button("覆盖导入", role: .destructive) {
                    if let data = pendingData, store.importData(data) {
                        flashToast($toast, "已导入")
                    } else {
                        flashToast($toast, "恢复失败，原数据保留")
                    }
                    pendingData = nil
                }
                Button("取消", role: .cancel) { pendingData = nil }
            } message: { Text("仅在验证备份后才恢复。现有文件保留恢复副本。") }
            .confirmationDialog("关闭自动备份？", isPresented: $showDisable) {
                Button("关闭", role: .destructive) { cloud.disable() }
                Button("取消", role: .cancel) {}
            } message: { Text("已保存的备份文件不会删除。") }
            .sheet(item: $passwordSheet, onDismiss: {
                if let (pass, action) = pendingPassword {
                    pendingPassword = nil
                    handlePassword(pass, action: action)
                } else {
                    pendingData = nil
                    pickedFolder = nil
                }
            }) { action in
                BackupPasswordSheet(title: action == .restore ? "解锁备份" : "设置备份密码",
                    confirm: action != .restore, action: { pass in
                        pendingPassword = (pass, action)
                        passwordSheet = nil
                    })
            }
            .overlay {
                if processing {
                    ZStack {
                        Color.black.opacity(0.65).ignoresSafeArea()
                        ProgressView("正在处理加密备份…").padding(24).background(.regularMaterial, in: RoundedRectangle(cornerRadius: 18))
                    }
                }
            }
        }
        .interactiveDismissDisabled(processing)
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(AtlasRadius.sheet)
        .presentationBackground(AtlasColor.bg)
    }

    private func validateImport(_ data: Data) {
        do {
            _ = try Store.decodeArchive(data)
            pendingData = data
            confirmImport = true
        } catch {
            pendingData = nil
            flashToast($toast, "备份不完整或不兼容，未修改数据")
        }
    }

    private func handlePassword(_ pass: String, action: PasswordAction) {
        if action == .cloud {
            guard let folder = pickedFolder else {
                pickingFolder = true
                showImporter = true
                return
            }
            pickedFolder = nil
            do {
                try cloud.configure(folder: folder, password: pass)
                if let data = store.exportData(), !store.isEmpty { cloud.schedule(data, immediate: true) }
            } catch { flashToast($toast, error.localizedDescription) }
            return
        }
        guard let data = action == .export ? store.exportData() : pendingData else {
            flashToast($toast, "没有可用的账本数据")
            return
        }
        processing = true
        Task {
            defer { processing = false }
            do {
                let output = try await Task.detached(priority: .userInitiated) {
                    if action == .export { return try PortableBackup.seal(data, password: pass) }
                    return try PortableBackup.open(data, password: pass)
                }.value
                if action == .export {
                    document = BackupDocument(data: output)
                    exportCSV = false
                    showExporter = true
                } else { validateImport(output) }
            } catch {
                flashToast($toast, error.localizedDescription)
                if action == .restore { passwordSheet = .restore }
            }
        }
    }

    private var backupHeader: some View {
        VStack(spacing: 8) {
            Image(systemName: "externaldrive.fill")
                .font(.system(size: 26, weight: .semibold))
                .foregroundStyle(AtlasColor.tint)
                .frame(width: 64, height: 64)
                .background(AtlasColor.tint.opacity(0.14), in: RoundedRectangle(cornerRadius: 18, style: .continuous))

            Text(backupLine)
                .font(.system(size: 13))
                .foregroundStyle(AtlasColor.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 6)
    }

    private var buildStamp: String {
        if let stamp = Bundle.main.infoDictionary?["AtlasBuild"] as? String, !stamp.isEmpty {
            return stamp
        }
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "—"
        return "build " + build
    }

    private var appVersion: String {
        let short = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "—"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "—"
        return "\(short) (\(build))"
    }

    private var backupLine: String {
        guard let last = [store.lastBackup, cloud.lastSuccess].compactMap({ $0 }).max() else { return "还没有备份过" }
        let days = Calendar.current.dateComponents([.day], from: last, to: Date()).day ?? 0
        if days <= 0 { return "今天已备份" }
        return "上次备份：\(days) 天前"
    }

    private static func stamp() -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyyMMdd-HHmm"
        return formatter.string(from: Date())
    }
}







private struct BackupPasswordSheet: View {
    @Environment(\.dismiss) private var dismiss
    let title: String
    let confirm: Bool
    let action: (String) -> Void
    @State private var password = ""
    @State private var again = ""
    var body: some View {
        NavigationStack {
            Form {
                Section {
                    SecureField("备份密码", text: $password).textContentType(confirm ? .newPassword : .password)
                    if confirm { SecureField("确认密码", text: $again).textContentType(.newPassword) }
                } footer: {
                    Text(confirm ? "至少 10 个字符。请牢记此密码，换机后需要它恢复数据；Atlas 无法找回忘记的密码。" : "输入创建此备份时使用的密码。")
                }
            }
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("取消") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("继续") { let value = password; password = ""; again = ""; action(value) }
                        .disabled(confirm ? password.count < 10 || password != again : password.isEmpty)
                }
            }
        }.presentationDetents([.medium, .large])
    }
}
