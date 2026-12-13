import Foundation

/// 一个物价记录
struct PriceItem: Identifiable, Codable, Hashable {
    var id: UUID
    var name: String
    var minPrice: Double
    var maxPrice: Double
    var category: String
    var createdAt: Date
    var updatedAt: Date

    static let uncategorized = "未分类"

    init(
        id: UUID = UUID(),
        name: String,
        minPrice: Double,
        maxPrice: Double,
        category: String,
        createdAt: Date = Date(),
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.name = name
        self.minPrice = minPrice
        self.maxPrice = maxPrice
        self.category = category
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }

    var priceRangeText: String {
        "\(PriceFormat.text(minPrice)) – \(PriceFormat.text(maxPrice))"
    }
}

enum PriceFormat {
    static func text(_ value: Double) -> String {
        if value.rounded() == value, abs(value) < 1_000_000_000 {
            return String(Int(value))
        }
        return String(format: "%.2f", value)
    }

    static func currency(_ value: Double) -> String {
        "¥" + text(value)
    }

    static let dateTime: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "yyyy-MM-dd HH:mm"
        return formatter
    }()
}
