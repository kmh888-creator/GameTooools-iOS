import SwiftUI

struct CategoryManageView: View {
    @ObservedObject var store: PriceStore
    @Environment(\.dismiss) private var dismiss

    @State private var newName = ""
    @State private var renaming: String?
    @State private var renameText = ""
    @State private var pendingDelete: String?

    var body: some View {
        NavigationStack {
            List {
                Section {
                    HStack(spacing: 10) {
                        TextField("输入新类型名称", text: $newName)
                        Button("添加") {
                            let trimmed = newName.trimmingCharacters(in: .whitespacesAndNewlines)
                            guard !trimmed.isEmpty else { return }
                            store.addCategory(trimmed)
                            newName = ""
                        }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.small)
                        .disabled(newName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                } footer: {
                    Text("物品里的类型选项就来自这份列表。")
                }

                Section("已有类型") {
                    if store.categories.isEmpty {
                        Text("还没有类型")
                            .foregroundStyle(.secondary)
                    }
                    ForEach(store.categories, id: \.self) { category in
                        HStack(spacing: 12) {
                            Text(category)
                            Spacer()
                            Text("\(store.itemCount(in: category)) 个物品")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        .contentShape(Rectangle())
                        .onTapGesture {
                            renameText = category
                            renaming = category
                        }
                        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                            Button(role: .destructive) {
                                pendingDelete = category
                            } label: {
                                Label("删除", systemImage: "trash")
                            }
                        }
                    }
                }
            }
            .navigationTitle("类型管理")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") { dismiss() }
                }
            }
            .alert("重命名类型", isPresented: Binding(
                get: { renaming != nil },
                set: { if !$0 { renaming = nil } }
            )) {
                TextField("类型名称", text: $renameText)
                Button("取消", role: .cancel) { renaming = nil }
                Button("保存") {
                    if let old = renaming {
                        store.renameCategory(old, to: renameText)
                    }
                    renaming = nil
                }
            } message: {
                Text("该类型下的物品会一起换成新名称。")
            }
            .confirmationDialog(
                "删除类型",
                isPresented: Binding(
                    get: { pendingDelete != nil },
                    set: { if !$0 { pendingDelete = nil } }
                ),
                titleVisibility: .visible,
                presenting: pendingDelete
            ) { category in
                Button("删除", role: .destructive) {
                    store.deleteCategory(category)
                    pendingDelete = nil
                }
                Button("取消", role: .cancel) { pendingDelete = nil }
            } message: { category in
                Text("「\(category)」下的物品会归入「\(PriceItem.uncategorized)」，不会被删除。")
            }
        }
    }
}

#Preview {
    CategoryManageView(store: PriceStore())
}
