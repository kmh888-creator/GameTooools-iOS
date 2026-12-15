import SwiftUI

// MARK: - 模型

enum VideoPlatform: String, CaseIterable, Identifiable {
    case bilibili
    case youtube

    var id: String { rawValue }
    var label: String {
        switch self {
        case .bilibili: return "B站"
        case .youtube: return "YouTube"
        }
    }
}

struct VideoItem: Identifiable, Hashable {
    let id: String
    let title: String
    let author: String
    let cover: String
    let duration: String
    let views: String
    let published: String
    let url: String
    let platform: VideoPlatform
}

struct VideoCategory: Identifiable, Hashable {
    let id: String
    let label: String
    private let zh: String
    private let en: String

    func query(_ platform: VideoPlatform) -> String {
        platform == .youtube ? en : zh
    }

    static let all: [VideoCategory] = [
        .init(id: "all", label: "综合",
              zh: "SimCity BuildIt", en: "SimCity BuildIt"),
        .init(id: "beginner", label: "新手",
              zh: "SimCity BuildIt 新手攻略", en: "SimCity BuildIt beginner guide"),
        .init(id: "layout", label: "布局",
              zh: "SimCity BuildIt 布局 攻略", en: "SimCity BuildIt best layout design"),
        .init(id: "production", label: "生产配方",
              zh: "SimCity BuildIt 生产 配方", en: "SimCity BuildIt production items guide"),
        .init(id: "money", label: "赚钱绿钞",
              zh: "SimCity BuildIt 赚钱 绿钞", en: "SimCity BuildIt earn simoleons neosimcash")
    ]
}

// MARK: - 仓库

enum VideoError: LocalizedError {
    case bilibiliBlocked(String)
    case youtubeUnreachable

    var errorDescription: String? {
        switch self {
        case .bilibiliBlocked(let m): return m
        case .youtubeUnreachable:
            return "YouTube 已改为直接打开官方网页，不再使用中转数据源。若当前网络无法打开 youtube.com，请更换网络后再试，或切回 B站。"
        }
    }

    var isYouTubeIssue: Bool {
        if case .youtubeUnreachable = self { return true }
        return false
    }
}

final class VideoRepository {
    private let ua = "Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X) " +
        "AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.0 Mobile/15E148 Safari/604.1"

    func search(_ platform: VideoPlatform, keyword: String) async throws -> [VideoItem] {
        switch platform {
        case .bilibili: return try await searchBilibili(keyword)
        case .youtube: return try await searchYouTube(keyword)
        }
    }

    // B站
    private func searchBilibili(_ keyword: String) async throws -> [VideoItem] {
        let encoded = keyword.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? keyword
        guard let url = URL(string:
            "https://api.bilibili.com/x/web-interface/search/type?search_type=video&page=1&keyword=\(encoded)")
        else { throw VideoError.bilibiliBlocked("关键词编码失败") }

        var req = URLRequest(url: url)
        req.setValue(ua, forHTTPHeaderField: "User-Agent")
        req.setValue("https://search.bilibili.com/", forHTTPHeaderField: "Referer")
        if let buvid = try? await fetchBuvid3() {
            req.setValue("buvid3=\(buvid)", forHTTPHeaderField: "Cookie")
        }

        let (data, response) = try await URLSession.shared.data(for: req)
        guard (response as? HTTPURLResponse)?.statusCode == 200,
              let text = String(data: data, encoding: .utf8) else {
            throw VideoError.bilibiliBlocked("无法连接 B站，可能是网络或风控限制")
        }
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.hasPrefix("<") || trimmed.isEmpty {
            throw VideoError.bilibiliBlocked("B站触发了安全验证，请稍后重试，或改用浏览器打开")
        }
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw VideoError.bilibiliBlocked("B站返回数据无法解析，可能触发了风控")
        }
        let code = json["code"] as? Int ?? -1
        guard code == 0 else {
            let msg = json["message"] as? String ?? "code=\(code)"
            throw VideoError.bilibiliBlocked("B站搜索失败（\(msg)），请稍后重试")
        }
        guard let dataObj = json["data"] as? [String: Any],
              let result = dataObj["result"] as? [[String: Any]] else { return [] }

        return result.compactMap { o in
            guard let bvid = o["bvid"] as? String, !bvid.isEmpty else { return nil }
            let pic = normalizeCover(o["pic"] as? String ?? "")
            return VideoItem(
                id: bvid,
                title: stripHtml(o["title"] as? String ?? ""),
                author: (o["author"] as? String)?.isEmpty == false ? o["author"] as! String : "未知 UP",
                cover: pic,
                duration: o["duration"] as? String ?? "",
                views: formatCount(o["play"]),
                published: "",
                url: "https://www.bilibili.com/video/\(bvid)",
                platform: .bilibili
            )
        }
    }

    private func fetchBuvid3() async throws -> String? {
        guard let url = URL(string: "https://api.bilibili.com/x/frontend/finger/spi") else { return nil }
        var req = URLRequest(url: url)
        req.setValue(ua, forHTTPHeaderField: "User-Agent")
        req.setValue("https://www.bilibili.com/", forHTTPHeaderField: "Referer")
        let (data, _) = try await URLSession.shared.data(for: req)
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let d = json["data"] as? [String: Any] else { return nil }
        return d["b_3"] as? String
    }

    // YouTube：不再使用公共 Invidious 中转解析（实例不稳定，受限网络下也常不可达）。
    // 与 B站风控兜底一致：直接提示并由用户打开官方网页搜索。
    private func searchYouTube(_ keyword: String) async throws -> [VideoItem] {
        throw VideoError.youtubeUnreachable
    }

    // helpers
    private func normalizeCover(_ s: String) -> String {
        if s.hasPrefix("//") { return "https:" + s }
        if s.hasPrefix("http://") { return "https://" + s.dropFirst(7) }
        return s
    }

    private func stripHtml(_ s: String) -> String {
        var r = s.replacingOccurrences(of: "<[^>]+>", with: "", options: .regularExpression)
        r = r.replacingOccurrences(of: "&amp;", with: "&")
            .replacingOccurrences(of: "&quot;", with: "\"")
            .replacingOccurrences(of: "&#39;", with: "'")
            .replacingOccurrences(of: "&lt;", with: "<")
            .replacingOccurrences(of: "&gt;", with: ">")
        return r.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func formatCount(_ value: Any?) -> String {
        let n: Int64
        if let x = value as? Int64 { n = x }
        else if let x = value as? Int { n = Int64(x) }
        else if let s = value as? String, let x = Int64(s) { n = x }
        else { return "" }
        if n >= 100_000_000 { return String(format: "%.1f亿", Double(n) / 100_000_000) }
        if n >= 10_000 { return String(format: "%.1f万", Double(n) / 10_000) }
        return "\(n)"
    }
}

// MARK: - Store

@MainActor
final class VideoStore: ObservableObject {
    @Published var platform: VideoPlatform = .bilibili
    @Published var category: VideoCategory = VideoCategory.all[0]
    @Published var customQuery = ""
    @Published private(set) var loading = true
    @Published private(set) var items: [VideoItem] = []
    @Published private(set) var error: String?
    @Published private(set) var isYouTubeIssue = false

    private let repo = VideoRepository()

    var keyword: String {
        customQuery.trimmingCharacters(in: .whitespaces).isEmpty
            ? category.query(platform)
            : customQuery
    }

    init() { load() }

    func selectPlatform(_ p: VideoPlatform) {
        guard p != platform else { return }
        platform = p
        load()
    }

    func selectCategory(_ c: VideoCategory) {
        if c.id == category.id && customQuery.isEmpty { return }
        category = c
        customQuery = ""
        load()
    }

    func submitSearch() { load() }
    func refresh() { load() }

    func searchURL() -> String {
        let q = keyword.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? keyword
        switch platform {
        case .bilibili: return "https://search.bilibili.com/all?keyword=\(q)"
        case .youtube: return "https://www.youtube.com/results?search_query=\(q)"
        }
    }

    private func load() {
        let kw = keyword
        let p = platform
        loading = true
        error = nil
        isYouTubeIssue = false
        Task {
            do {
                let result = try await repo.search(p, keyword: kw)
                items = result
                loading = false
                error = result.isEmpty ? "没有找到相关视频，换个关键词试试" : nil
            } catch let e as VideoError {
                items = []
                loading = false
                error = e.errorDescription
                isYouTubeIssue = e.isYouTubeIssue
            } catch {
                items = []
                loading = false
                self.error = "加载失败，请稍后重试"
            }
        }
    }
}

// MARK: - 视图

struct VideoFeedView: View {
    @ObservedObject var store: VideoStore
    let onOpenVideo: (VideoItem) -> Void
    let onOpenURL: (String) -> Void

    private let columns = [
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12)
    ]

    var body: some View {
        VStack(spacing: 10) {
            HStack {
                Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                TextField(
                    store.platform == .youtube ? "搜索 YouTube（建议英文）" : "搜索 B站视频",
                    text: $store.customQuery
                )
                .textFieldStyle(.plain)
                .onSubmit { store.submitSearch() }
                if !store.customQuery.isEmpty {
                    Button {
                        store.customQuery = ""
                        store.submitSearch()
                    } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary) }
                    .buttonStyle(.plain)
                }
            }
            .padding(10)
            .background(Color(.secondarySystemGroupedBackground), in: Capsule())
            .padding(.horizontal, 16)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(VideoCategory.all) { c in
                        chip(c.label, on: store.category.id == c.id && store.customQuery.isEmpty) {
                            store.selectCategory(c)
                        }
                    }
                }
                .padding(.horizontal, 16)
            }

            if store.loading {
                Spacer(); ProgressView("正在加载视频…"); Spacer()
            } else if let err = store.error, store.items.isEmpty {
                errorView(err)
            } else {
                ScrollView {
                    LazyVGrid(columns: columns, spacing: 12) {
                        ForEach(store.items) { item in
                            VideoCard(item: item) { onOpenVideo(item) }
                        }
                    }
                    .padding(.horizontal, 16)
                    Text(store.platform == .youtube
                         ? "YouTube 需在可访问其官网的网络下使用；点击将打开官方网页。"
                         : "结果来自 B站实时搜索；版权归原作者所有，点击在系统浏览器打开。")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .padding(.vertical, 12)
                }
            }
        }
    }

    private func chip(_ title: String, on: Bool, action: @escaping () -> Void) -> some View {
        Button {
            withAnimation(.snappy(duration: 0.2)) { action() }
        } label: {
            Text(title)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(on ? .white : .primary)
                .padding(.horizontal, 14).frame(height: 32)
                .background(Capsule().fill(on ? Color.accentColor : Color(.secondarySystemGroupedBackground)))
        }
        .buttonStyle(.plain)
    }

    private func errorView(_ message: String) -> some View {
        VStack(spacing: 14) {
            Spacer()
            Image(systemName: "play.circle")
                .font(.system(size: 46)).foregroundStyle(.secondary)
            Text(message).font(.subheadline).foregroundStyle(.secondary).multilineTextAlignment(.center)
            HStack(spacing: 12) {
                Button { store.refresh() } label: {
                    Label("重试", systemImage: "arrow.clockwise")
                }
                .buttonStyle(.borderedProminent)
                Button { onOpenURL(store.searchURL()) } label: {
                    Label("打开官方网页搜索", systemImage: "safari")
                }
                .buttonStyle(.bordered)
            }
            if store.isYouTubeIssue {
                Text("YouTube 需在可访问其官网的网络下使用；也可切换回 B站。")
                    .font(.caption2).foregroundStyle(.secondary)
            }
            Spacer()
        }
        .padding(24)
    }
}

private struct VideoCard: View {
    let item: VideoItem
    let onClick: () -> Void

    var body: some View {
        Button(action: onClick) {
            VStack(alignment: .leading, spacing: 8) {
                ZStack(alignment: .bottomTrailing) {
                    Rectangle()
                        .fill(Color(.secondarySystemGroupedBackground))
                        .aspectRatio(16/9, contentMode: .fit)
                        .overlay {
                            if let url = URL(string: item.cover), !item.cover.isEmpty {
                                AsyncImage(url: url) { phase in
                                    switch phase {
                                    case .success(let img):
                                        img.resizable().scaledToFill()
                                    default:
                                        Image(systemName: "play.circle")
                                            .font(.system(size: 34))
                                            .foregroundStyle(.secondary)
                                    }
                                }
                            } else {
                                Image(systemName: "play.circle")
                                    .font(.system(size: 34))
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .clipped()
                    if !item.duration.isEmpty {
                        Text(item.duration)
                            .font(.caption2.weight(.medium))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 5).padding(.vertical, 1)
                            .background(Color.black.opacity(0.75), in: RoundedRectangle(cornerRadius: 4))
                            .padding(6)
                    }
                }
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

                VStack(alignment: .leading, spacing: 3) {
                    Text(item.title)
                        .font(.subheadline.weight(.semibold))
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                    Text(meta)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                .padding(.horizontal, 2)
                .padding(.bottom, 8)
            }
        }
        .buttonStyle(.plain)
    }

    private var meta: String {
        var parts = [item.author]
        if !item.views.isEmpty { parts.append("\(item.views)播放") }
        if !item.published.isEmpty { parts.append(item.published) }
        return parts.joined(separator: " · ")
    }
}
