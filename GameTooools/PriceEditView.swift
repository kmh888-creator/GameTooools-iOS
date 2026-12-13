import SwiftUI

struct PriceEditView: View {
    @ObservedObject var store: PriceStore
    let item: PriceItem?

    @Environment(\.dismiss) private var dismiss

    @State private var name = ""
    @State private var minText = ""
    @State private var maxText = ""
    @State private var category = PriceItem.uncategorized
    @State private var didFill = false
    @State private var errorText: String?
    @State private var showingNewCategory = false
    @State private var newCategory = ""

    private var isEditing: Bool { item != nil }

    var body: some View {
        NavigationStack {
            Form {
                Section("物品") {
                    TextField("物品名称", text: $name)
                }

                Section("价格") {
                    HStack {
                        Text("最低价")
                        Spacer()
                        TextField("0", text: $minText)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                            .frame(maxWidth: 160)
                    }
                    HStack {
                        Text("最高价")
                        Spacer()
                        TextField("0", text: $maxText)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                            .frame(maxWidth: 160)
                    }
                }

                Section {
                    Picker("类型", selection: $category) {
                        ForEach(store.categories, id: \.self) { name in
                            Text(name).tag(name)
                        }
                    }
                    Button("新建类型") {
                        newCategory = ""
                        showingNewCategory = true
                    }
                } header: {
                    Text("类型")
                } footer: {
                    Text("类型列表来自「类型管理」，可在主界面右上角维护。")
                }

                if let errorText, !errorText.isEmpty {
                    Section {
                        Text(errorText)
                            .font(.footnote)
                            .foregroundStyle(.red)
                    }
                }
            }
            .navigationTitle(isEditing ? "编辑物品" : "添加物品")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") { save() }
                        .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
            .task { fillIfNeeded() }
            .alert("新建类型", isPresented: $showingNewCategory) {
                TextField("类型名称", text: $newCategory)
                Button("取消", role: .cancel) {}
                Button("添加") {
                    let trimmed = newCategory.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard !trimmed.isEmpty else { return }
                    store.ensureCategory(trimmed)
                    category = trimmed
                }
            } message: {
                Text("新类型会同时出现在类型管理里。")
            }
        }
    }

    private func fillIfNeeded() {
        guard !didFill else { return }
        didFill = true
        guard let item else {
            if category.isEmpty || !store.categories.contains(category) {
                category = store.categories.first ?? PriceItem.uncategorized
            }
            return
        }
        name = item.name
        minText = PriceFormat.text(item.minPrice)
        maxText = PriceFormat.text(item.maxPrice)
        category = item.category
    }

    private func save() {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            errorText = "物品名称不能为空"
            return
        }
        guard let minValue = parse(minText), minValue >= 0 else {
            errorText = "最低价格式不正确"
            return
        }
        guard let maxValue = parse(maxText), maxValue >= 0 else {
            errorText = "最高价格式不正确"
            return
        }
        guard maxValue >= minValue else {
            errorText = "最高价不能低于最低价"
            return
        }

        if let item {
            var updated = item
            updated.name = trimmed
            updated.minPrice = minValue
            updated.maxPrice = maxValue
            updated.category = category
            updated.updatedAt = Date()
            store.update(updated)
        } else {
            store.addItem(
                PriceItem(
                    name: trimmed,
                    minPrice: minValue,
                    maxPrice: maxValue,
                    category: category
                )
            )
        }
        dismiss()
    }

    private func parse(_ text: String) -> Double? {
        let normalized = text
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: ",", with: ".")
        return Double(normalized)
    }
}

#Preview {
    PriceEditView(store: PriceStore(), item: nil)
}
