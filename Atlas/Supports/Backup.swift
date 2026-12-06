import PhotosUI
import SwiftUI
import UniformTypeIdentifiers
import UIKit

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
    @Environment(\.scenePhase) private var scenePhase
    @StateObject private var authorization = SensitiveActionAuthorizer()

    @State private var showExporter = false
    @State private var pickingFolder = false
    @State private var exportCSV = false
    @State private var pendingPassword: (String, PasswordAction)?
    @State private var passwordSheet: PasswordAction?
    @State private var processing = false
    @State private var pickedFolder: URL?
    @State private var showDisable = false
    @ObservedObject private var cloud = CloudBackup.shared
    @ObservedObject private var reminders = NotificationScheduler.shared
    private enum PasswordAction: String, Identifiable { case export, restore, cloud; var id: String { rawValue } }
    @State private var showImporter = false
    @State private var document = BackupDocument()
    @State private var toast: String?
    @State private var confirmImport = false
    @State private var confirmLocalRecovery = false
    @State private var localRecoverySummary = ""
    @State private var importSummary = ""
    @State private var operationGeneration = UUID()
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
                                .accessibilityIdentifier("atlas.backup.export")
                                SheetDivider()
                                ValueRow(title: cloud.enabled ? "更换自动备份位置" : "开启自动备份", tint: AtlasColor.tint) {
                                    pickingFolder = true
                                    showImporter = true
                                }
                                if cloud.enabled {
                                    SheetDivider()
                                    ValueRow(title: "立即备份", value: cloud.busy ? "处理中" : "", tint: AtlasColor.tint) {
                                        Task {
                                            guard let permit = await authorize("立即备份 Atlas 账本"), authorization.isValid(permit) else { return }
                                            if let data = store.exportData() { cloud.schedule(data, immediate: true) }
                                            else { flashToast($toast, "原账本暂不可读取，请先恢复") }
                                        }
                                    }
                                    .disabled(cloud.busy || authorization.busy)
                                    SheetDivider()
                                    ValueRow(title: "关闭自动备份", tint: AtlasColor.danger) { showDisable = true }
                                }
                                SheetDivider()
                                ValueRow(title: "导入备份", tint: AtlasColor.tint) {
                                    pickingFolder = false
                                    showImporter = true
                                }
                                .accessibilityIdentifier("atlas.backup.import")
                                if store.hasRecovery {
                                    SheetDivider()
                                    ValueRow(title: "恢复上次本机版本", tint: AtlasColor.tint) {
                                        do { localRecoverySummary = try store.recoverySummary(); confirmLocalRecovery = true }
                                        catch { flashToast($toast, "本机恢复版本暂不可读取：" + error.localizedDescription) }
                                    }
                                        .accessibilityIdentifier("atlas.backup.local-recovery")
                                }
                                SheetDivider()
                                ValueRow(title: "导出 CSV（明文，不含密码）", tint: AtlasColor.tint) {
                                    Task {
                                        guard let permit = await authorize("导出个人资料"), authorization.isValid(permit) else { return }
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
                            Text("自动备份会合并更改；切到后台时会尽力完成。旧备份不会自动删除，可在“文件”中管理。本机恢复版本仅用于误导入回退，换设备请用加密备份。")
                                .font(.caption).foregroundStyle(AtlasColor.tertiary)
                        }
                        .staggerIn(1)

                        VStack(alignment: .leading, spacing: 8) {
                            SheetHeader(title: "安全")
                            SheetGroup {
                                ToggleRow(title: "启动时要求身份验证", isOn: Binding(get: { requireUnlock }, set: { value in
                                    Task {
                                        guard let permit = await authorize(value ? "开启 Atlas 应用锁" : "关闭 Atlas 应用锁"), authorization.isValid(permit) else { return }
                                        requireUnlock = value
                                    }
                                }))
                                SheetDivider()
                                ToggleRow(title: "打码显示", isOn: $maskOn)
                            }
                            Text("打码只影响显示：邮箱变 a•••@g•••，号码只留后四位，数据本身不变。")
                                .font(.caption)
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
                                .font(.caption)
                                .foregroundStyle(AtlasColor.tertiary)
                                .padding(.horizontal, 4)
                        }
                        .staggerIn(2)

                        VStack(alignment: .leading, spacing: 8) {
                            SheetHeader(title: "到期提醒")
                            SheetGroup {
                                ValueRow(title: reminders.authorized ? "更新到期提醒" : "开启到期提醒", tint: AtlasColor.tint) {
                                    NotificationScheduler.sync(entities: store.assets, requestPermission: true)
                                }
                                SheetDivider()
                                ValueRow(title: "打开系统通知设置", tint: AtlasColor.tint) {
                                    if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
                                }
                            }
                            Text(reminders.status).font(.caption).foregroundStyle(AtlasColor.secondary)
                            Text("仅提醒已启用到期日的在用资产，锁屏不显示资产名称。实际送达由系统管理。")
                                .font(.caption).foregroundStyle(AtlasColor.tertiary)
                        }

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
                            .font(.caption)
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
                    SheetDoneButton(title: "完成") { dismiss() }.disabled(processing || authorization.busy)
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
                    readBackup(url)
                case .failure:
                    flashToast($toast, "选择文件失败")
                }
            }
            .confirmationDialog("恢复这份备份？", isPresented: $confirmImport, titleVisibility: .visible) {
                Button("替换并恢复", role: .destructive) {
                    Task {
                        guard let permit = await authorize("恢复备份并替换 Atlas 账本"), authorization.isValid(permit) else { pendingData = nil; return }
                        if let data = pendingData, store.importData(data) { flashToast($toast, "已恢复备份") }
                        else { flashToast($toast, "恢复失败，原数据保留") }
                        pendingData = nil
                    }
                }
                Button("取消", role: .cancel) { pendingData = nil }
            } message: { Text(importSummary + "\n当前账本会被替换，并保留为可恢复的本机版本。") }
            .confirmationDialog("恢复上次本机版本？", isPresented: $confirmLocalRecovery, titleVisibility: .visible) {
                Button("恢复本机版本", role: .destructive) {
                    Task {
                        guard let permit = await authorize("恢复 Atlas 上次本机版本"), authorization.isValid(permit) else { return }
                        flashToast($toast, store.restorePreviousVersion() ? "已恢复本机版本" : "恢复失败，原数据保留")
                    }
                }
                Button("取消", role: .cancel) {}
            } message: { Text(localRecoverySummary + "\n这会恢复上次导入前的账本；当前版本也会保留为本机恢复版本。此副本需要原本机密钥，不能用来换设备。") }
            .confirmationDialog("关闭自动备份？", isPresented: $showDisable) {
                Button("关闭", role: .destructive) {
                    Task {
                        guard let permit = await authorize("关闭 Atlas 自动备份"), authorization.isValid(permit) else { return }
                        do { try cloud.disable(); flashToast($toast, "自动备份已关闭") }
                        catch { flashToast($toast, error.localizedDescription) }
                    }
                }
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
                if processing || authorization.busy {
                    ZStack {
                        Color.black.opacity(0.65).ignoresSafeArea()
                        ProgressView(authorization.busy ? "等待身份验证…" : "正在处理备份…").padding(24).background(.regularMaterial, in: RoundedRectangle(cornerRadius: 18))
                    }
                }
            }
        }
        .interactiveDismissDisabled(processing || authorization.busy)
        .onChange(of: scenePhase) { _, phase in
            if phase == .background { cancelSensitiveWork() }
        }
        .onDisappear {
            // Discard asynchronous permits if this settings presentation is removed.
            // Keep modal input state; presenting Files or a password sheet must not erase it.
            authorization.invalidate()
            operationGeneration = UUID()
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(AtlasRadius.sheet)
        .presentationBackground(AtlasColor.bg)
    }

    private func validateImport(_ data: Data) {
        do {
            let archive = try Store.decodeArchive(data)
            importSummary = "备份内有 \(archive.identities.count) 个联系方式、\(archive.platforms.count) 个平台、\(archive.accounts.count) 个账户、\(archive.assets.count) 条资产或随手记。"
            if !archive.migrationWarnings.isEmpty {
                importSummary += "\n" + archive.migrationWarnings.joined(separator: "\n")
            }
            pendingData = data
            confirmImport = true
        } catch {
            pendingData = nil
            flashToast($toast, "备份不完整或不兼容，未修改数据")
        }
    }

    private func handlePassword(_ pass: String, action: PasswordAction) {
        let operation = operationGeneration
        processing = true
        Task {
            defer { if operation == operationGeneration { processing = false } }
            do {
                try PortableBackup.validatePassword(pass, creating: action != .restore)
                var permit: SensitiveActionAuthorizer.Permit?
                if action != .restore {
                    permit = await authorize(action == .cloud ? "设置 Atlas 自动备份位置和密码" : "导出 Atlas 完整加密备份")
                    guard let permit, authorization.isValid(permit), operation == operationGeneration else { return }
                }
                if action == .cloud {
                    guard let folder = pickedFolder else { throw VaultError.invalidArchive("请重新选择备份文件夹。") }
                    pickedFolder = nil
                    try cloud.configure(folder: folder, password: pass)
                    if let data = store.exportData() { cloud.schedule(data, immediate: true) }
                    else { flashToast($toast, "自动备份已设置；请先恢复可读取的账本。") }
                    return
                }
                guard let data = action == .export ? store.exportData() : pendingData else {
                    throw VaultError.invalidArchive("没有可用的账本数据。")
                }
                let output = try await Task.detached(priority: .userInitiated) {
                    if action == .export { return try PortableBackup.seal(data, password: pass) }
                    return try PortableBackup.open(data, password: pass)
                }.value
                guard operation == operationGeneration, scenePhase != .background else { return }
                if action == .export {
                    guard let permit, authorization.isValid(permit) else { return }
                    document = BackupDocument(data: output)
                    exportCSV = false
                    showExporter = true
                } else { validateImport(output) }
            } catch {
                guard operation == operationGeneration, scenePhase != .background else { return }
                flashToast($toast, error.localizedDescription)
                if action == .restore { passwordSheet = .restore }
            }
        }
    }

    private func authorize(_ reason: String) async -> SensitiveActionAuthorizer.Permit? {
        let permit = await authorization.authorize(reason)
        if permit == nil, scenePhase != .background {
            flashToast($toast, authorization.failureMessage ?? "操作未执行，请重试。")
        }
        return permit
    }

    private func readBackup(_ url: URL) {
        operationGeneration = UUID()
        let operation = operationGeneration
        processing = true
        Task {
            defer { if operation == operationGeneration { processing = false } }
            do {
                let data = try await Task.detached(priority: .userInitiated) { try BackupFileReader.read(url) }.value
                guard operation == operationGeneration, scenePhase != .background else { return }
                pendingData = data
                if PortableBackup.isEncrypted(data) { passwordSheet = .restore }
                else { validateImport(data) }
            } catch {
                guard operation == operationGeneration, scenePhase != .background else { return }
                flashToast($toast, "读取备份失败：" + error.localizedDescription)
            }
        }
    }

    private func cancelSensitiveWork() {
        authorization.invalidate()
        operationGeneration = UUID()
        pendingPassword = nil
        pendingData = nil
        pickedFolder = nil
        passwordSheet = nil
        confirmImport = false
        confirmLocalRecovery = false
        showExporter = false
        showImporter = false
        document = BackupDocument()
        processing = false
    }

    private var backupHeader: some View {
        VStack(spacing: 8) {
            Image(systemName: "externaldrive.fill")
                .font(.system(size: 26, weight: .semibold))
                .foregroundStyle(AtlasColor.tint)
                .frame(width: 64, height: 64)
                .background(AtlasColor.tint.opacity(0.14), in: RoundedRectangle(cornerRadius: 18, style: .continuous))

            Text(backupLine)
                .font(.subheadline)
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
        if store.storageBlocked { return "本机账本暂不可读取，请从备份恢复" }
        if cloud.enabled && (cloud.busy || cloud.nextAttempt != nil) { return "自动备份处理中" }
        guard let last = [store.lastBackup, cloud.lastSuccess].compactMap({ $0 }).max() else { return "还没有备份过" }
        return "最近备份记录：" + last.formatted(date: .abbreviated, time: .shortened)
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
                        .textInputAutocapitalization(.never).autocorrectionDisabled()
                        .accessibilityIdentifier("atlas.backup.password")
                    if confirm {
                        SecureField("确认密码", text: $again).textContentType(.newPassword)
                            .textInputAutocapitalization(.never).autocorrectionDisabled()
                            .accessibilityIdentifier("atlas.backup.confirm-password")
                    }
                } footer: {
                    Text(confirm ? "至少 10 个字符，最多 1024 字节。请牢记此密码，换机后需要它恢复数据；Atlas 无法找回忘记的密码。" : "输入创建此备份时使用的密码。")
                    if !password.isEmpty, let issue = PortableBackup.passwordIssue(password, creating: confirm) {
                        Text(issue).foregroundStyle(.red)
                    } else if confirm && !again.isEmpty && password != again {
                        Text("两次输入的密码还不一致。").foregroundStyle(.red)
                    }
                }
            }
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("取消") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("继续") { let value = password; password = ""; again = ""; action(value) }
                        .disabled(PortableBackup.passwordIssue(password, creating: confirm) != nil || (confirm && password != again))
                        .accessibilityIdentifier("atlas.backup.password-continue")
                }
            }
        }.presentationDetents([.medium, .large])
    }
}
