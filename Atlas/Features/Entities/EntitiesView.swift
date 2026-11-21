import SwiftUI

struct EntitiesView: View {
    private struct Row: Identifiable {
        let id = UUID()
        let title: String
        let subtitle: String
        let hex: UInt32
        let symbol: String
    }

    private struct SectionGroup: Identifiable {
        let id = UUID()
        let title: String
        let rows: [Row]
    }

    private var groups: [SectionGroup] {
        [
            SectionGroup(title: "邮箱", rows: [
                Row(title: "me@gmail.com", subtitle: "主力邮箱 · 6 个网站", hex: 0x0A84FF, symbol: "envelope.fill"),
                Row(title: "dev@outlook.com", subtitle: "开发专用 · 3 个网站", hex: 0xBF5AF2, symbol: "envelope.fill")
            ]),
            SectionGroup(title: "手机号", rows: [
                Row(title: "+86 138 0000 1234", subtitle: "中国移动 · 已实名", hex: 0x30D158, symbol: "simcard.fill")
            ]),
            SectionGroup(title: "卡片", rows: [
                Row(title: "OneKey · 4321", subtitle: "Visa 虚拟卡 · 2028/09", hex: 0xFF9F0A, symbol: "creditcard.fill")
            ]),
            SectionGroup(title: "服务器", rows: [
                Row(title: "Lightsail 东京", subtitle: "AWS · Linux/2GB · 节点 A", hex: 0xFF9900, symbol: "server.rack")
            ])
        ]
    }

    var body: some View {
        NavigationStack {
            List {
                ForEach(groups) { group in
                    Section(group.title) {
                        ForEach(group.rows) { row in
                            HStack(spacing: 12) {
                                Image(systemName: row.symbol)
                                    .font(.system(size: 15, weight: .semibold))
                                    .foregroundStyle(Color(hex: row.hex))
                                    .frame(width: 30, height: 30)
                                    .background(
                                        Color(hex: row.hex).opacity(0.16),
                                        in: RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    )

                                VStack(alignment: .leading, spacing: 2) {
                                    Text(row.title)
                                        .font(AtlasFont.cell)
                                    Text(row.subtitle)
                                        .font(.system(size: 13))
                                        .foregroundStyle(AtlasColor.secondary)
                                }

                                Spacer(minLength: 0)
                            }
                            .padding(.vertical, 2)
                        }
                    }
                }
            }
            .listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
            .background(AtlasColor.bg)
            .navigationTitle("实体")
        }
    }
}
