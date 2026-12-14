import SwiftUI

struct PriceListView: View {
    @ObservedObject var store: PriceStore
    let onSwitchGame: (GameMode) -> Void

    @State private var query = ""
    @State private var selectedCategory: String?
    @State private var addingItem = false
    @State private var editingItem: PriceItem?
    @State private var showingCategories = false
    @State private var pendingDelete: PriceItem?

    // MARK: - 派生数据：先搜索，再筛选

    private var searchedItems: [PriceItem] {
        let keyword = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let sorted = store.items.sorted { $0.updatedAt > $1.updatedAt }
        guard !keyword.isEmpty else { return sorted }
        return sorted.filter { $0.name.localizedCaseInsensitiveContains(keyword) }
    }

    /// 筛选可选类型只来自搜索结果，搜索隐藏掉的结果不参与筛选
    private var availableCategories: [String] {
        Array(Set(searchedItems.map { $0.category }))
            .sorted { $0.localizedStandardCompare($1) == .orderedAscending }
    }

    private var visibleItems: [PriceItem] {
        guard let category = selectedCategory else { return searchedItems }
        return searchedItems.filter { $0.category == category }
    }

    var body: some View {
        List {
            Section {
                chipRow
            }
            .listRowInsets(EdgeInsets(top: 2, leading: 0, bottom: 6, trailing: 0))
            .listRowBackground(Color.clear)
            .listRowSeparator(.hidden)

            if visibleItems.isEmpty {
                Section {
                    emptyState
                }
                .listRowBackground(Color.clear)
                .listRowSeparator(.hidden)
            } else {
                Section {
                    ForEach(visibleItems) { item in
                        row(for: item)
                    }
                }
            }
        }
        .listStyle(.insetGrouped)
        .scrollDismissesKeyboard(.interactively)
        .navigationTitle("物价")
        .navigationBarTitleDisplayMode(.large)
        .searchable(
            text: $query,
            placement: .navigationBarDrawer(displayMode: .always),
            prompt: "搜索物品名称"
        )
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                GameSwitchMenu(current: .custom, onSelect: onSwitchGame)
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    showingCategories = true
                } label: {
                    Image(systemName: "square.grid.2x2")
                }
                .accessibilityLabel("类型管理")
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    addingItem = true
                } label: {
                    Image(systemName: "plus")
                }
                .accessibilityLabel("添加物品")
            }
        }
        .sheet(isPresented: $addingItem) {
            PriceEditView(store: store, item: nil)
        }
        .sheet(item: $editingItem) { item in
            PriceEditView(store: store, item: item)
        }
        .sheet(isPresented: $showingCategories) {
            CategoryManageView(store: store)
        }
        .confirmationDialog(
            "删除物品",
            isPresented: Binding(
                get: { pendingDelete != nil },
                set: { if !$0 { pendingDelete = nil } }
            ),
            titleVisibility: .visible,
            presenting: pendingDelete
        ) { item in
            Button("删除", role: .destructive) {
                store.delete(item)
                pendingDelete = nil
            }
            Button("取消", role: .cancel) {
                pendingDelete = nil
            }
        } message: { item in
            Text("确定删除「\(item.name)」吗？删除后无法恢复。")
        }
        .onChange(of: availableCategories) { _, newValue in
            if let category = selectedCategory, !newValue.contains(category) {
                selectedCategory = nil
            }
        }
    }

    // MARK: - 子视图

    private var chipRow: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                chip(title: "全部", isOn: selectedCategory == nil) {
                    selectedCategory = nil
                }
                ForEach(availableCategories, id: \.self) { category in
                    chip(title: category, isOn: selectedCategory == category) {
                        selectedCategory = category
                    }
                }
            }
            .padding(.horizontal, 16)
        }
    }

    private func chip(title: String, isOn: Bool, action: @escaping () -> Void) -> some View {
        Button {
            withAnimation(.snappy(duration: 0.2)) {
                action()
            }
        } label: {
            Text(title)
                .font(.system(size: 14, weight: .medium))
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

    private var emptyState: some View {
        VStack(spacing: 10) {
            Image(systemName: "shippingbox")
                .font(.system(size: 34, weight: .regular))
                .foregroundStyle(.tertiary)
            Text(query.isEmpty && selectedCategory == nil ? "还没有物品" : "没有匹配的物品")
                .font(.headline)
            Text(query.isEmpty && selectedCategory == nil ? "点右上角「+」添加第一个物价记录" : "换个关键词或筛选类型试试")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 48)
    }

    private func row(for item: PriceItem) -> some View {
        NavigationLink {
            PriceDetailView(itemID: item.id, store: store)
        } label: {
            VStack(alignment: .leading, spacing: 5) {
                Text(item.name)
                    .font(.headline)
                    .lineLimit(1)

                HStack(spacing: 8) {
                    Text(item.priceRangeText)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)

                    Text(item.category)
                        .font(.caption.weight(.medium))
                        .foregroundStyle(Color.accentColor)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background(Color.accentColor.opacity(0.12), in: Capsule(style: .continuous))
                }
            }
            .padding(.vertical, 3)
        }
        .contextMenu {
            Button {
                editingItem = item
            } label: {
                Label("编辑", systemImage: "pencil")
            }

            NavigationLink {
                PriceDetailView(itemID: item.id, store: store)
            } label: {
                Label("详细信息", systemImage: "info.circle")
            }

            Divider()

            Button(role: .destructive) {
                pendingDelete = item
            } label: {
                Label("删除", systemImage: "trash")
            }
        }
        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
            Button(role: .destructive) {
                pendingDelete = item
            } label: {
                Label("删除", systemImage: "trash")
            }
        }
    }
}

#Preview {
    NavigationStack {
        PriceListView(store: PriceStore(), onSwitchGame: { _ in })
    }
}
