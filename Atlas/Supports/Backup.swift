import SwiftUI
import UniformTypeIdentifiers

/// 备份文件（.json），用于导出 / 导入
struct BackupDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.json] }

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
    @State private var showImporter = false
    @State private var showCSV = false
    @State private var csvDocument = BackupDocument()
    @State private var document = BackupDocument()
    @State private var toast: String?
    @State private var confirmImport = false
    @State private var pendingData: Data?
    @AppStorage("atlas.requireUnlock") private var requireUnlock = false

    var body: some View {
        NavigationStack {
            ZStack {
                AtlasColor.bg.ignoresSafeArea()

                ScrollView {
                    VStack(spacing: 20) {
                        backupHeader.staggerIn(0)

                        VStack(alignment: .leading, spacing: 8) {
                            SheetHeader(title: "备份")
                            SheetGroup {
                                ValueRow(title: "导出备份", tint: AtlasColor.tint) {
                                    if let data = store.exportData() {
                                        document = BackupDocument(data: data)
                                        showExporter = true
                                    }
                                }
                                SheetDivider()
                                ValueRow(title: "导入备份", tint: AtlasColor.tint) {
                                    showImporter = true
                                }
                                SheetDivider()
                                ValueRow(title: "导出 CSV（给 Excel）", tint: AtlasColor.tint) {
                                    if let data = store.csvData() {
                                        csvDocument = BackupDocument(data: data)
                                        showCSV = true
                                    }
                                }
                            }
                        }
                        .staggerIn(1)

                        VStack(alignment: .leading, spacing: 8) {
                            SheetHeader(title: "安全")
                            SheetGroup {
                                ToggleRow(title: "启动时要求 Face ID", isOn: $requireUnlock)
                            }
                            Text("关闭时随时可看，隐藏号码请用「打码」开关（下一版）。")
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
                                ValueRow(title: "同步", value: "未开启")
                            }
                        }
                        .staggerIn(2)

                        Text("所有数据只保存在这台设备上。换机或重装前，先导出备份。")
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
            .fileExporter(
                isPresented: $showExporter,
                document: document,
                contentType: .json,
                defaultFilename: "atlas-backup-\(Self.stamp())"
            ) { result in
                switch result {
                case .success: flashToast($toast, "备份已导出")
                case .failure: flashToast($toast, "导出失败")
                }
            }
            .fileExporter(
                isPresented: $showCSV,
                document: csvDocument,
                contentType: .commaSeparatedText,
                defaultFilename: "atlas-\(Self.stamp())"
            ) { result in
                switch result {
                case .success: flashToast($toast, "CSV 已导出")
                case .failure: flashToast($toast, "导出失败")
                }
            }
            .fileImporter(isPresented: $showImporter, allowedContentTypes: [.json]) { result in
                switch result {
                case .success(let url):
                    guard url.startAccessingSecurityScopedResource() else { return }
                    defer { url.stopAccessingSecurityScopedResource() }
                    if let data = try? Data(contentsOf: url) {
                        pendingData = data
                        confirmImport = true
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
                        flashToast($toast, "这不是 Atlas 的备份")
                    }
                    pendingData = nil
                }
                Button("取消", role: .cancel) { pendingData = nil }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(AtlasRadius.sheet)
        .presentationBackground(AtlasColor.bg)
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
        guard let last = store.lastBackup else { return "还没有备份过" }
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





