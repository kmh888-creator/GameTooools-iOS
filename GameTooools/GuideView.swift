import SwiftUI

/// 攻略信息流：双列卡片，点卡片进入内置浏览器打开对应链接。
struct GuideView: View {
    @ObservedObject var store: GuideStore
    let onOpenGuide: (GuideEntry) -> Void

    @State private var selectedPlatform: String?

    private var guides: [GuideEntry] { store.doc?.guides ?? [] }

    private var platforms: [String] {
        Array(Set(guides.map(\.platform))).sorted()
    }

    private var visibleGuides: [GuideEntry] {
        guard let platform = selectedPlatform else { return guides }
        return guides.filter { $0.platform == platform }
    }

    private let columns = [
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12)
    ]

    var body: some View {
        Group {
            if store.loading && store.doc == nil {
                ProgressView("正在载入攻略…")
            } else if store.doc == nil {
                ContentUnavailableView {
                    Label("攻略数据加载失败", systemImage: "tray")
                } description: {
                    Text("内置数据读取异常，请更新到最新版本。")
                } actions: {
                    Button("重试") { store.load() }
                        .buttonStyle(.bordered)
                }
            } else {
                listContent
            }
        }
        .onChange(of: platforms) { _, newValue in
            if let selected = selectedPlatform, !newValue.contains(selected) {
                selectedPlatform = nil
            }
        }
    }

    private var listContent: some View {
        ScrollView {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    chip(title: "全部", isOn: selectedPlatform == nil) {
                        selectedPlatform = nil
                    }
                    ForEach(platforms, id: \.self) { platform in
                        chip(title: platform, isOn: selectedPlatform == platform) {
                            selectedPlatform = platform
                        }
                    }
                }
                .padding(.horizontal, 4)
            }

            LazyVGrid(columns: columns, spacing: 12) {
                ForEach(visibleGuides) { entry in
                    GuideCard(entry: entry) { onOpenGuide(entry) }
                }
            }
            .padding(.top, 8)

            if let updated = store.doc?.updated {
                Text("卡片为聚合的外部平台链接，内容由对应平台提供；更新于 \(updated)")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .padding(.vertical, 12)
            }
        }
    }

    private func chip(title: String, isOn: Bool, action: @escaping () -> Void) -> some View {
        Button {
            withAnimation(.snappy(duration: 0.2)) { action() }
        } label: {
            Text(title)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(isOn ? Color.white : Color.primary)
                .padding(.horizontal, 14)
                .frame(height: 32)
                .background {
                    Capsule(style: .continuous)
                        .fill(isOn ? Color.accentColor : Color(.secondarySystemGroupedBackground))
                }
        }
        .buttonStyle(.plain)
    }
}

private struct GuideCard: View {
    let entry: GuideEntry
    let onClick: () -> Void

    var body: some View {
        Button(action: onClick) {
            VStack(alignment: .leading, spacing: 8) {
                ZStack {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(Color.accentColor.opacity(0.12))
                        .frame(height: 96)
                    Text(entry.platform)
                        .font(.headline)
                        .foregroundStyle(Color.accentColor)
                }
                VStack(alignment: .leading, spacing: 4) {
                    Text(entry.title)
                        .font(.subheadline.weight(.semibold))
                        .lineLimit(2)
                    Text(entry.summary)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(3)
                    Text(entry.tag)
                        .font(.caption.weight(.medium))
                        .foregroundStyle(Color.accentColor)
                }
                .padding(.horizontal, 10)
                .padding(.bottom, 10)
            }
        }
        .buttonStyle(.plain)
    }
}
