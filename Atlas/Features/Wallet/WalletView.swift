import SwiftUI

/// 卡包横滑：原生滚动吸附 + scrollTransition 驱动 Coverflow 位姿。
/// 位姿公式来自 app.js:319 —— rotateY(±16°) / scale(1-0.12|d|) / opacity(1-0.35|d|)。
struct WalletView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let identities: [Identity]
    let cardWidth: CGFloat
    @Binding var currentID: UUID?
    var onSelect: (Identity) -> Void

    private var height: CGFloat { cardWidth / AtlasCard.aspect + 64 }

    private var currentIndex: Int {
        guard let currentID,
              let index = identities.firstIndex(where: { $0.id == currentID }) else { return 0 }
        return index
    }

    var body: some View {
        VStack(spacing: 14) {
            if identities.isEmpty {
                VStack(spacing: 10) {
                    Image(systemName: "person.crop.circle.badge.plus").font(.system(size: 42)).foregroundStyle(AtlasColor.tint)
                    Text("还没有邮箱或手机号").font(.headline)
                    Text("点右上角添加邮箱或手机号").font(.caption).foregroundStyle(AtlasColor.secondary)
                }.frame(maxWidth: .infinity).frame(height: height)
            } else { ScrollView(.horizontal) {
                LazyHStack(spacing: 0) {
                    ForEach(identities) { identity in
                        Button {
                            onSelect(identity)
                        } label: {
                            IdentityCardView(
                                identity: identity,
                                width: cardWidth,
                                focused: currentID == identity.id
                            )
                            .contentShape(.interaction, RoundedRectangle(cornerRadius: AtlasRadius.card, style: .continuous))
                        }
                        .buttonStyle(.plain)
                        .accessibilityElement(children: .ignore)
                        .accessibilityAddTraits(.isButton)
                        .accessibilityLabel("\(identity.kind.title)，\(identity.label)，\(Mask.of(identity.value))")
                        .accessibilityHint("打开详情")
                        .accessibilityValue(currentID == identity.id ? "当前卡片" : "")
                        .accessibilityIdentifier("atlas.wallet.identity." + identity.id.uuidString)
                        .accessibilityAction { onSelect(identity) }
                        .containerRelativeFrame(.horizontal)
                        .scrollTransition(.interactive, axis: .horizontal) { [reduceMotion] content, phase in
                            let d = reduceMotion ? 0 : phase.value
                            let ad = min(abs(d), 1.6)
                            return content
                                .rotation3DEffect(
                                    .degrees(Double(d) * -16),
                                    axis: (x: 0, y: 1, z: 0),
                                    perspective: 0.55
                                )
                                .scaleEffect(1 - ad * 0.12)
                                .opacity(1 - ad * 0.35)
                        }
                        .id(identity.id)
                    }
                }
                .scrollTargetLayout()
            }
            .scrollTargetBehavior(.viewAligned)
            .scrollPosition(id: $currentID)
            .scrollIndicators(.hidden)
            .frame(height: height)
            .transaction { transaction in transaction.animation = nil }
            .sensoryFeedback(.selection, trigger: currentID)

            Dots(count: identities.count, index: currentIndex) }
        }
        .onAppear {
            if currentID == nil { currentID = identities.first?.id }
        }
        .onChange(of: identities.map(\.id)) { _, ids in
            if let currentID, ids.contains(currentID) { return }
            self.currentID = ids.first
        }
    }
}

/// 圆点指示器：当前项拉长成 18pt 胶囊（对应 .dots i.on）
struct Dots: View {
    let count: Int
    let index: Int
    var body: some View {
        Group {
            if count > 7 {
                Text("\(min(index + 1, count)) / \(count)").font(.caption.monospacedDigit()).foregroundStyle(AtlasColor.secondary)
            } else {
                HStack(spacing: 7) {
                    ForEach(0..<max(count, 1), id: \.self) { item in
                        Capsule().fill(item == index ? Color.white : Color.white.opacity(0.25))
                            .frame(width: item == index ? 18 : 7, height: 7)
                    }
                }
            }
        }.frame(minHeight: 20)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("卡包位置")
            .accessibilityValue("\(min(index + 1, count)) / \(count)")
            .accessibilityIdentifier("atlas.wallet.position")
    }
}
