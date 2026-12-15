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
            return "无法连接 YouTube 数据源。该平台通常需要境外网络，请确认网络后重试，或用内置浏览器直接打开 YouTube 搜索。"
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

    private let invidiousHosts = [
        "https://yewtu.be",
        "https://invidious.nerdvpn.de",
        "https://inv.nadeko.net",
        "https://invidious.privacyredirect.com",
        "https://iv.ggtyler.dev"
    ]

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
            throw VideoError.bilibiliBlocked("B站触发了安全验证，请稍后重试，或改用内置浏览器打开")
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

    // YouTube via Invidious
    private func searchYouTube(_ keyword: String) async throws -> [VideoItem] {
        let encoded = keyword.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? keyword

        for host in invidiousHosts {
            guard let url = URL(string: "\(host)/api/v1/search?q=\(encoded)&type=video&page=1") else { continue }
            var req = URLRequest(url: url)
            req.timeoutInterval = 8
            req.setValue(ua, forHTTPHeaderField: "User-Agent")
            req.setValue("\(host)/", forHTTPHeaderField: "Referer")
            do {
                let (data, resp) = try await URLSession.shared.data(for: req)
                guard (resp as? HTTPURLResponse)?.statusCode == 200,
                      let arr = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]]
                else { continue }

                let items: [VideoItem] = arr.compactMap { o in
                    guard let videoId = o["videoId"] as? String, !videoId.isEmpty else { return nil }
                    return VideoItem(
                        id: videoId,
                        title: o["title"] as? String ?? "未命名视频",
                        author: o["author"] as? String ?? "未知频道",
                        cover: pickThumb(host, o["videoThumbnails"] as? [[String: Any]]),
                        duration: formatSeconds(o["lengthSeconds"]),
                        views: formatCount(o["viewCount"]),
                        published: o["publishedText"] as? String ?? "",
                        url: "https://www.youtube.com/watch?v=\(videoId)",
                        platform: .youtube
                    )
                }
                if !items.isEmpty { return items }
            } catch {
                continue
            }
        }
        throw VideoError.youtubeUnreachable
    }

    private func pickThumb(_ host: String, _ thumbs: [[String: Any]]?) -> String {
        guard let thumbs, !thumbs.isEmpty else { return "" }
        let urls = thumbs.compactMap { $0["url"] as? String }.filter { !$0.isEmpty }
        guard let raw = urls.last ?? urls.first else { return "" }
        if raw.hasPrefix("//") { return "https:" + raw }
        if raw.hasPrefix("http") { return raw }
        if raw.hasPrefix("/") { return host + raw }
        return host + "/" + raw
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

    private func formatSeconds(_ value: Any?) -> String {
        let sec: Int64
        if let x = value as? Int64 { sec = x }
        else if let x = value as? Int { sec = Int64(x) }
        else { return "" }
        if sec <= 0 { return "" }
        let h = sec / 3600, m = (sec % 3600) / 60, s = sec % 60
        if h > 0 { return String(format: "%d:%02d:%02d", h, m, s) }
        return String(format: "%d:%02d", m, s)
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
                         ? "结果来自 YouTube 公共镜像搜索，需境外网络；版权归原作者所有。"
                         : "结果来自 B站实时搜索；版权归原作者所有，点击在内置浏览器打开。")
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
                    Label("浏览器打开搜索", systemImage: "safari")
                }
                .buttonStyle(.bordered)
            }
            if store.isYouTubeIssue {
                Text("YouTube 需在可访问境外网络的环境下加载；也可切换回 B站。")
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
