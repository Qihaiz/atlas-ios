import SwiftUI

/// 时间轴：把身份 / 平台 / 账户 / 资产按「什么时候加进来的」串成一条线。
struct TimelineSheet: View {
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss

    private struct Beat: Identifiable {
        let id: String
        let date: Date
        let layer: String
        let title: String
        let subtitle: String
        let symbol: String
        let color: Color
    }

    private struct Month: Identifiable {
        let id: String
        let title: String
        let beats: [Beat]
    }

    private var beats: [Beat] {
        var list: [Beat] = []

        for identity in store.identities {
            guard let created = identity.createdAt else { continue }
            list.append(
                Beat(
                    id: "i-" + identity.id.uuidString,
                    date: created,
                    layer: "身份",
                    title: Mask.of(identity.label.isEmpty ? identity.value : identity.label),
                    subtitle: identity.kind.title,
                    symbol: identity.kind.symbol,
                    color: identity.skin.color
                )
            )
        }

        let platforms = Dictionary(uniqueKeysWithValues: store.platforms.map { ($0.id, $0) })

        for platform in store.platforms {
            list.append(
                Beat(
                    id: "p-" + platform.id.uuidString,
                    date: platform.createdAt,
                    layer: "平台",
                    title: platform.name,
                    subtitle: platform.domain.isEmpty ? platform.category : platform.domain,
                    symbol: "square.grid.2x2.fill",
                    color: platform.color
                )
            )
        }

        for account in store.accounts {
            let platform = platforms[account.platformID]
            let name = account.username.isEmpty ? (platform?.name ?? "未命名账户") : account.username
            list.append(
                Beat(
                    id: "a-" + account.id.uuidString,
                    date: account.createdAt,
                    layer: "账户",
                    title: Mask.of(name),
                    subtitle: platform?.name ?? account.loginMethod.title,
                    symbol: "person.crop.circle.fill",
                    color: platform?.color ?? AtlasColor.tint
                )
            )
        }

        for asset in store.assets {
            list.append(
                Beat(
                    id: "e-" + asset.id.uuidString,
                    date: asset.createdAt,
                    layer: asset.kind.title,
                    title: Mask.of(asset.name.isEmpty ? "未命名" : asset.name),
                    subtitle: asset.subtitle,
                    symbol: asset.kind.symbol,
                    color: AtlasColor.amber
                )
            )
        }

        return list.sorted { $0.date > $1.date }
    }

    private var months: [Month] {
        let calendar = Calendar.current
        var order: [String] = []
        var buckets: [String: [Beat]] = [:]

        for beat in beats {
            let parts = calendar.dateComponents([.year, .month], from: beat.date)
            let key = "\(parts.year ?? 0)-\(parts.month ?? 0)"
            if buckets[key] == nil {
                buckets[key] = []
                order.append(key)
            }
            buckets[key]?.append(beat)
        }

        return order.map { key in
            let beats = buckets[key] ?? []
            return Month(id: key, title: Self.monthTitle(key), beats: beats)
        }
    }

    private static func monthTitle(_ key: String) -> String {
        let pieces = key.split(separator: "-")
        guard pieces.count == 2 else { return key }
        return "\(pieces[0]) 年 \(pieces[1]) 月"
    }

    var body: some View {
        NavigationStack {
            ZStack {
                AtlasBackdrop()

                ScrollView {
                    VStack(alignment: .leading, spacing: 22) {
                        header

                        if months.isEmpty {
                            emptyState
                        } else {
                            ForEach(Array(months.enumerated()), id: \.element.id) { index, month in
                                monthBlock(month)
                                    .staggerIn(index)
                            }
                        }
                    }
                    .padding(.horizontal, 18)
                    .padding(.top, 6)
                    .padding(.bottom, 50)
                }
                .scrollIndicators(.hidden)
            }
            .navigationTitle("时间轴")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    SheetDoneButton(title: "完成") { dismiss() }
                }
            }
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(AtlasRadius.sheet)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("\(beats.count) 条记录")
                .font(AtlasFont.count)
                .foregroundStyle(AtlasColor.label)
            Text("身份、平台、账户、资产按加入时间排下来，越新越靠上。")
                .font(.system(size: 13))
                .foregroundStyle(AtlasColor.secondary)
        }
        .padding(.top, 8)
        .staggerIn(0)
    }

    private var emptyState: some View {
        VStack(spacing: 10) {
            Image(systemName: "clock")
                .font(.system(size: 30, weight: .semibold))
                .foregroundStyle(AtlasColor.tertiary)
            Text("还没有记录")
                .font(.system(size: 14))
                .foregroundStyle(AtlasColor.tertiary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 60)
    }

    private func monthBlock(_ month: Month) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 10) {
                Text(month.title)
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundStyle(AtlasColor.label)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(AtlasColor.fill, in: Capsule())

                Rectangle()
                    .fill(AtlasColor.separator)
                    .frame(height: 1)
            }
            .padding(.bottom, 6)

            ForEach(month.beats) { beat in
                row(beat)
            }
        }
    }

    private func row(_ beat: Beat) -> some View {
        HStack(alignment: .top, spacing: 14) {
            VStack(spacing: 0) {
                Circle()
                    .fill(beat.color)
                    .frame(width: 9, height: 9)
                    .overlay {
                        Circle()
                            .stroke(beat.color.opacity(0.22), lineWidth: 5)
                            .scaleEffect(1.9)
                    }
                    .padding(.top, 16)

                Rectangle()
                    .fill(
                        LinearGradient(
                            colors: [beat.color.opacity(0.28), AtlasColor.separator],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .frame(width: 1.2)
                    .frame(maxHeight: .infinity)
            }
            .frame(width: 12)

            HStack(spacing: 12) {
                Image(systemName: beat.symbol)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(beat.color)
                    .frame(width: 34, height: 34)
                    .background(beat.color.opacity(0.15), in: RoundedRectangle(cornerRadius: 11, style: .continuous))

                VStack(alignment: .leading, spacing: 2) {
                    Text(beat.title)
                        .font(.system(size: 15, weight: .medium))
                        .foregroundStyle(AtlasColor.label)
                        .lineLimit(1)
                    Text(beat.subtitle.isEmpty ? beat.layer : beat.layer + " · " + beat.subtitle)
                        .font(.system(size: 12))
                        .foregroundStyle(AtlasColor.secondary)
                        .lineLimit(1)
                }

                Spacer(minLength: 8)

                Text(Self.dayText(beat.date))
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(AtlasColor.tertiary)
                    .monospacedDigit()
            }
            .padding(.vertical, 10)
            .padding(.horizontal, 12)
            .atlasSurface(radius: 16)
            .padding(.bottom, 8)
        }
    }

    private static func dayText(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "M/d"
        return formatter.string(from: date)
    }
}
