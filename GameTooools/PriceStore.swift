import Foundation
import Combine

/// 本地数据仓库：物品 + 类型，存成一个 JSON 文件（沙盒 Application Support 目录）。
@MainActor
final class PriceStore: ObservableObject {

    @Published private(set) var items: [PriceItem] = []
    @Published private(set) var categories: [String] = []

    private struct Payload: Codable {
        var items: [PriceItem]
        var categories: [String]
    }

    private let fileURL: URL

    init() {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        try? FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)
        fileURL = base.appendingPathComponent("pricelist.json")
        load()
    }

    // MARK: - 物品

    func item(with id: UUID) -> PriceItem? {
        items.first { $0.id == id }
    }

    func addItem(_ item: PriceItem) {
        items.append(item)
        ensureCategory(item.category)
        save()
    }

    func update(_ item: PriceItem) {
        guard let index = items.firstIndex(where: { $0.id == item.id }) else { return }
        items[index] = item
        ensureCategory(item.category)
        save()
    }

    func delete(_ item: PriceItem) {
        items.removeAll { $0.id == item.id }
        save()
    }

    func itemCount(in category: String) -> Int {
        items.filter { $0.category == category }.count
    }

    // MARK: - 类型

    func ensureCategory(_ name: String) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        if !categories.contains(trimmed) {
            categories.append(trimmed)
        }
    }

    @discardableResult
    func addCategory(_ name: String) -> Bool {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !categories.contains(trimmed) else { return false }
        categories.append(trimmed)
        save()
        return true
    }

    @discardableResult
    func renameCategory(_ old: String, to new: String) -> Bool {
        let trimmed = new.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, old != trimmed, !categories.contains(trimmed) else { return false }
        if let index = categories.firstIndex(of: old) {
            categories[index] = trimmed
        }
        for index in items.indices where items[index].category == old {
            items[index].category = trimmed
            items[index].updatedAt = Date()
        }
        save()
        return true
    }

    func deleteCategory(_ name: String) {
        categories.removeAll { $0 == name }
        for index in items.indices where items[index].category == name {
            items[index].category = PriceItem.uncategorized
            items[index].updatedAt = Date()
        }
        save()
    }

    // MARK: - 持久化

    private func load() {
        guard let data = try? Data(contentsOf: fileURL) else {
            categories = ["装备", "材料", "消耗品"]
            return
        }
        let decoder = JSONDecoder()
        guard let payload = try? decoder.decode(Payload.self, from: data) else {
            categories = ["装备", "材料", "消耗品"]
            return
        }
        items = payload.items
        categories = payload.categories
    }

    private func save() {
        let payload = Payload(items: items, categories: categories)
        let encoder = JSONEncoder()
        encoder.outputFormatting = .prettyPrinted
        guard let data = try? encoder.encode(payload) else { return }
        try? data.write(to: fileURL, options: .atomic)
    }
}
