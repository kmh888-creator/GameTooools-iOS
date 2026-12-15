import Foundation
import Combine

/// 只读游戏百科条目（社区整理攻略，在线拉取、内置兜底，不可编辑）。
struct WikiEntry: Identifiable, Codable, Hashable {
    let id: String
    let title: String
    let titleEn: String?
    let category: String
    let summary: String
    let body: [String]
    let tags: [String]?

    var displayCategory: String { category.isEmpty ? "其他" : category }
    var displayTags: [String] { tags ?? [] }
}

struct WikiDoc: Codable {
    let game: String?
    let gameZh: String?
    let version: Int?
    let updated: String?
    let source: String?
    let sourceUrl: String?
    let entries: [WikiEntry]
}

/// 攻略信息流卡片：聚合外部平台链接，只读，点进内置浏览器打开。
struct GuideEntry: Identifiable, Codable, Hashable {
    let id: String
    let title: String
    let platform: String
    let tag: String
    let summary: String
    let url: String
}

struct GuideDoc: Codable {
    let game: String?
    let gameZh: String?
    let version: Int?
    let updated: String?
    let source: String?
    let sourceUrl: String?
    let guides: [GuideEntry]
}

@MainActor
final class GuideStore: ObservableObject {
    @Published private(set) var doc: GuideDoc?
    @Published private(set) var loading = true
    @Published private(set) var remoteUpdated = false

    private let remoteURL = URL(
        string: "https://cdn.jsdelivr.net/gh/kmh888-creator/GameTooools-iOS@main/GameTooools/simcity_buildit_guides.json"
    )

    init() { load() }

    func load() {
        loading = true
        Task {
            let bundled = Self.loadBundled()
            doc = bundled
            loading = false
            if let remote = await loadRemote(), !remote.guides.isEmpty {
                doc = remote
                remoteUpdated = true
            }
        }
    }

    private static func loadBundled() -> GuideDoc? {
        guard let url = Bundle.main.url(forResource: "simcity_buildit_guides", withExtension: "json"),
              let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(GuideDoc.self, from: data)
    }

    private func loadRemote() async -> GuideDoc? {
        guard let url = remoteURL else { return nil }
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 4
        config.timeoutIntervalForResource = 6
        let session = URLSession(configuration: config)
        do {
            let (data, response) = try await session.data(from: url)
            guard (response as? HTTPURLResponse)?.statusCode == 200 else { return nil }
            return try JSONDecoder().decode(GuideDoc.self, from: data)
        } catch {
            return nil
        }
    }
}

@MainActor
final class WikiStore: ObservableObject {
    @Published private(set) var doc: WikiDoc?
    @Published private(set) var loading = true
    @Published private(set) var remoteUpdated = false

    /// 与 GitHub 仓库 main 分支保持一致；jsDelivr 在国内通常更易访问。
    private let remoteURL = URL(
        string: "https://cdn.jsdelivr.net/gh/kmh888-creator/GameTooools-iOS@main/GameTooools/simcity_buildit_wiki.json"
    )

    init() {
        load()
    }

    func load() {
        loading = true
        Task {
            let bundled = Self.loadBundled()
            doc = bundled
            loading = false

            if let remote = await loadRemote(), !remote.entries.isEmpty {
                doc = remote
                remoteUpdated = true
            }
        }
    }

    private static func loadBundled() -> WikiDoc? {
        guard let url = Bundle.main.url(forResource: "simcity_buildit_wiki", withExtension: "json"),
              let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(WikiDoc.self, from: data)
    }

    private func loadRemote() async -> WikiDoc? {
        guard let url = remoteURL else { return nil }
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 4
        config.timeoutIntervalForResource = 6
        let session = URLSession(configuration: config)
        do {
            let (data, response) = try await session.data(from: url)
            guard (response as? HTTPURLResponse)?.statusCode == 200 else { return nil }
            return try JSONDecoder().decode(WikiDoc.self, from: data)
        } catch {
            return nil
        }
    }
}
