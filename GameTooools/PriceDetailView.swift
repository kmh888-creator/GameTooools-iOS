import SwiftUI

struct PriceDetailView: View {
    let itemID: UUID
    @ObservedObject var store: PriceStore

    @State private var editing = false

    private var item: PriceItem? { store.item(with: itemID) }

    var body: some View {
        Group {
            if let item {
                List {
                    Section("物品") {
                        LabeledContent("名称", value: item.name)
                        LabeledContent("最低价", value: PriceFormat.currency(item.minPrice))
                        LabeledContent("最高价", value: PriceFormat.currency(item.maxPrice))
                        LabeledContent("价差", value: PriceFormat.currency(max(0, item.maxPrice - item.minPrice)))
                        LabeledContent("类型", value: item.category)
                    }

                    Section("记录") {
                        LabeledContent("创建时间", value: PriceFormat.dateTime.string(from: item.createdAt))
                        LabeledContent("更新时间", value: PriceFormat.dateTime.string(from: item.updatedAt))
                    }
                }
                .navigationTitle(item.name)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("编辑") { editing = true }
                    }
                }
                .sheet(isPresented: $editing) {
                    PriceEditView(store: store, item: item)
                }
            } else {
                ContentUnavailableView("物品不存在", systemImage: "questionmark.folder")
            }
        }
    }
}
