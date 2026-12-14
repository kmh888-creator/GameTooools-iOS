import Foundation
import Combine

/// 只读游戏物价目录条目（社区整理的默认价 / 最高限价，非实时交易行行情）。
struct CatalogItem: Identifiable, Codable, Hashable {
    let id: String
    let name: String
    let nameZh: String?
    let category: String?
    let minutes: Int?
    let defaultPrice: Int?
    let maxPrice: Int?
    let materials: String?

    var displayZh: String { nameZh?.isEmpty == false ? nameZh! : name }
    var displayCategory: String { category?.isEmpty == false ? category! : "其他" }
    var displayMaterials: String { materials ?? "" }
}

struct Catalog: Codable {
    let game: String?
    let gameZh: String?
    let version: Int?
    let updated: String?
    let source: String?
    let sourceUrl: String?
    let items: [CatalogItem]
}

@MainActor
final class CatalogStore: ObservableObject {
    @Published private(set) var catalog: Catalog?
    @Published private(set) var loading = true
    @Published private(set) var remoteUpdated = false

    /// 与 GitHub 仓库 main 分支保持一致；jsDelivr 在国内通常更易访问。
    private let remoteURL = URL(
        string: "https://cdn.jsdelivr.net/gh/kmh888-creator/GameTooools-iOS@main/GameTooools/simcity_buildit.json"
    )

    init() {
        load()
    }

    func load() {
        loading = true
        Task {
            let bundled = Self.loadBundled()
            catalog = bundled
            loading = false

            if let remote = await loadRemote(), !remote.items.isEmpty {
                catalog = remote
                remoteUpdated = true
            }
        }
    }

    private static func loadBundled() -> Catalog? {
        guard let url = Bundle.main.url(forResource: "simcity_buildit", withExtension: "json"),
              let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(Catalog.self, from: data)
    }

    private func loadRemote() async -> Catalog? {
        guard let url = remoteURL else { return nil }
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 4
        config.timeoutIntervalForResource = 6
        let session = URLSession(configuration: config)
        do {
            let (data, response) = try await session.data(from: url)
            guard (response as? HTTPURLResponse)?.statusCode == 200 else { return nil }
            return try JSONDecoder().decode(Catalog.self, from: data)
        } catch {
            return nil
        }
    }
}
