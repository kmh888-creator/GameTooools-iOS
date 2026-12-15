import SwiftUI

/// 只读游戏物价目录（SimCity BuildIt）。
/// 数据为内置社区定价表，可被远程 JSON 静默更新；不提供编辑能力。
struct CatalogView: View {
    @ObservedObject var store: CatalogStore
    let onSwitchGame: (GameMode) -> Void

    @State private var query = ""
    @State private var selectedCategory: String?

    private var items: [CatalogItem] { store.catalog?.items ?? [] }

    private var searchedItems: [CatalogItem] {
        let keyword = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !keyword.isEmpty else { return items }
        return items.filter {
            $0.name.localizedCaseInsensitiveContains(keyword)
                || $0.displayZh.localizedCaseInsensitiveContains(keyword)
                || $0.displayCategory.localizedCaseInsensitiveContains(keyword)
        }
    }

    private var categories: [String] {
        Array(Set(searchedItems.map(\.displayCategory)))
            .sorted { $0.localizedStandardCompare($1) == .orderedAscending }
    }

    private var visibleItems: [CatalogItem] {
        guard let category = selectedCategory else { return searchedItems }
        return searchedItems.filter { $0.displayCategory == category }
    }

    var body: some View {
        Group {
            if store.loading && store.catalog == nil {
                ProgressView("正在载入物价…")
            } else if store.catalog == nil {
                ContentUnavailableView {
                    Label("物价数据加载失败", systemImage: "tray")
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
        .navigationBarTitleDisplayMode(.large)
        .navigationTitle("游戏物价")
        .searchable(text: $query, prompt: "搜索中英文名 / 分类")
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                GameSwitchMenu(current: .simcity, onSelect: onSwitchGame)
            }
            ToolbarItem(placement: .topBarTrailing) {
                if let urlString = store.catalog?.sourceUrl,
                   let url = URL(string: urlString) {
                    Link(destination: url) {
                        Image(systemName: "safari")
                    }
                    .accessibilityLabel("打开数据来源")
                }
            }
        }
        .onChange(of: categories) { _, newValue in
            if let selected = selectedCategory, !newValue.contains(selected) {
                selectedCategory = nil
            }
        }
    }

    private var listContent: some View {
        List {
            Section {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        chip(title: "全部", isOn: selectedCategory == nil) {
                            selectedCategory = nil
                        }
                        ForEach(categories, id: \.self) { category in
                            chip(title: category, isOn: selectedCategory == category) {
                                selectedCategory = category
                            }
                        }
                    }
                    .padding(.horizontal, 4)
                }
            }
            .listRowInsets(EdgeInsets(top: 4, leading: 12, bottom: 8, trailing: 12))
            .listRowBackground(Color.clear)
            .listRowSeparator(.hidden)

            if visibleItems.isEmpty {
                Section {
                    ContentUnavailableView.search(text: query)
                }
                .listRowBackground(Color.clear)
            } else {
                Section {
                    ForEach(visibleItems) { item in
                        NavigationLink {
                            CatalogDetailView(item: item, updated: store.catalog?.updated)
                        } label: {
                            CatalogRow(item: item)
                        }
                    }
                }
            }

            if let updated = store.catalog?.updated {
                Section {
                    Text("价格为社区整理的默认价 / 最高限价，非实时交易行挂单；生产时间为单件制作时长，不含原材料制备，以游戏内当前版本为准。更新于 \(updated)")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .listStyle(.insetGrouped)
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

private struct CatalogRow: View {
    let item: CatalogItem

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(item.displayZh)
                .font(.headline)
            if item.nameZh != nil {
                Text(item.name)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            HStack(spacing: 8) {
                Text(priceLine)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                Text(item.displayCategory)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(Color.accentColor)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 2)
                    .background(Color.accentColor.opacity(0.12), in: Capsule())
            }
        }
        .padding(.vertical, 3)
    }

    private var priceLine: String {
        var parts = [
            "默认 \(item.defaultPrice.map(String.init) ?? "—")",
            "最高 \(item.maxPrice.map(String.init) ?? "—")"
        ]
        if let minutes = item.minutes { parts.append("生产 \(Self.formatMinutes(minutes))") }
        return parts.joined(separator: " · ")
    }

    fileprivate static func formatMinutes(_ minutes: Int) -> String {
        if minutes < 60 { return "\(minutes)分" }
        let h = minutes / 60
        let m = minutes % 60
        return m == 0 ? "\(h)小时" : "\(h)小时\(m)分"
    }
}

private struct CatalogDetailView: View {
    let item: CatalogItem
    let updated: String?

    var body: some View {
        List {
            Section("价格") {
                LabeledContent("默认价", value: item.defaultPrice.map(String.init) ?? "—")
                LabeledContent("最高限价", value: item.maxPrice.map(String.init) ?? "—")
                if let minutes = item.minutes {
                    LabeledContent("生产时间", value: CatalogRow.formatMinutes(minutes))
                }
            }
            Section("分类与材料") {
                LabeledContent("分类", value: item.displayCategory)
                if !item.displayMaterials.isEmpty {
                    LabeledContent("所需材料", value: item.displayMaterials)
                }
            }
            if let updated {
                Section {
                    Text("数据更新于 \(updated)，社区整理，仅供参考。")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .navigationTitle(item.displayZh)
        .navigationBarTitleDisplayMode(.inline)
    }
}
