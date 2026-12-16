import SwiftUI
import UIKit
import SafariServices

private enum WikiMode: String {
    case wiki
    case video
}

/// 应用内 Safari（SFSafariViewController）需要 URL 作为全屏 cover 的 item。
private struct SafariItem: Identifiable {
    let id = UUID()
    let url: URL
}

/// 「百科与攻略」：右上角在百科条目与实时视频攻略之间切换；
/// 视频源可在右上角切换 B站 / YouTube，YouTube 需境外网络并先提示。
struct WikiView: View {
    @ObservedObject var store: WikiStore
    @StateObject private var videoStore = VideoStore()

    @State private var mode: WikiMode = .wiki
    @State private var query = ""
    @State private var selectedCategory: String?
    @State private var safariItem: SafariItem?
    @State private var showYtAlert = false
    @State private var ytConfirmed = false

    private var entries: [WikiEntry] { store.doc?.entries ?? [] }

    private var searchedEntries: [WikiEntry] {
        let keyword = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !keyword.isEmpty else { return entries }
        return entries.filter {
            $0.title.localizedCaseInsensitiveContains(keyword)
                || ($0.titleEn ?? "").localizedCaseInsensitiveContains(keyword)
                || $0.summary.localizedCaseInsensitiveContains(keyword)
                || $0.displayCategory.localizedCaseInsensitiveContains(keyword)
                || $0.displayTags.contains { $0.localizedCaseInsensitiveContains(keyword) }
        }
    }

    private var categories: [String] {
        Array(Set(searchedEntries.map(\.displayCategory)))
            .sorted { $0.localizedStandardCompare($1) == .orderedAscending }
    }

    private var visibleEntries: [WikiEntry] {
        guard let category = selectedCategory else { return searchedEntries }
        return searchedEntries.filter { $0.displayCategory == category }
    }

    var body: some View {
        Group {
            if mode == .video {
                VideoFeedView(
                    store: videoStore,
                    onOpenVideo: { item in openInAppSafari(item.url) },
                    onOpenURL: { url in openInAppSafari(url) }
                )
            } else if store.loading && store.doc == nil {
                ProgressView("正在载入百科…")
            } else if store.doc == nil {
                ContentUnavailableView {
                    Label("百科数据加载失败", systemImage: "tray")
                } description: {
                    Text("内置数据读取异常，请更新到最新版本。")
                } actions: {
                    Button("重试") { store.load() }
                        .buttonStyle(.bordered)
                }
            } else {
                wikiContent
            }
        }
        .navigationBarTitleDisplayMode(.large)
        .navigationTitle(mode == .video ? "视频攻略" : "百科与攻略")
        .searchable(text: $query, prompt: "搜索条目 / 标签 / 分类")
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                WikiSwitchMenu()
            }
            ToolbarItemGroup(placement: .topBarTrailing) {
                if mode == .video {
                    Menu {
                        Button {
                            videoStore.selectPlatform(.bilibili)
                        } label: {
                            Label("B站（国内直连）", systemImage: "tv")
                        }
                        Button {
                            if ytConfirmed {
                                videoStore.selectPlatform(.youtube)
                            } else {
                                showYtAlert = true
                            }
                        } label: {
                            Label("YouTube（需境外网络）", systemImage: "play.rectangle")
                        }
                    } label: {
                        HStack(spacing: 4) {
                            Text(videoStore.platform == .youtube ? "YouTube" : "B站")
                                .font(.subheadline.weight(.semibold))
                            Image(systemName: "chevron.down").font(.caption2.weight(.semibold))
                        }
                    }
                    Button("百科") { mode = .wiki }
                } else {
                    Button("攻略") { mode = .video }
                }
            }
        }
        .alert("切换到 YouTube", isPresented: $showYtAlert) {
            Button("取消", role: .cancel) {}
            Button("仍要切换") {
                ytConfirmed = true
                videoStore.selectPlatform(.youtube)
            }
        } message: {
            Text("YouTube 数据源与封面需要在可访问境外网络的环境下加载，当前网络可能无法显示内容。是否仍要切换？")
        }
        .fullScreenCover(item: $safariItem) { item in
            InAppSafariView(url: item.url)
                .ignoresSafeArea()
        }
        .onChange(of: categories) { _, newValue in
            if let selected = selectedCategory, !newValue.contains(selected) {
                selectedCategory = nil
            }
        }
    }

    /// 在应用内用 Safari 打开（SFSafariViewController），不跳出到 Safari App。
    private func openInAppSafari(_ urlString: String) {
        guard let url = URL(string: urlString) else { return }
        safariItem = SafariItem(url: url)
    }

    private var wikiContent: some View {
        List {
            Section {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        chip(title: "全部", isOn: selectedCategory == nil) {
                            selectedCategory = nil
                        }
                        ForEach(categories, id: \.self) { category in
                            chip(title: category, isOn: selectedCategory == category) {
                                selectedCategory = category
                            }
                        }
                    }
                    .padding(.horizontal, 4)
                }
            }
            .listRowInsets(EdgeInsets(top: 4, leading: 12, bottom: 8, trailing: 12))
            .listRowBackground(Color.clear)
            .listRowSeparator(.hidden)

            if visibleEntries.isEmpty {
                Section {
                    ContentUnavailableView.search(text: query)
                }
                .listRowBackground(Color.clear)
            } else {
                Section {
                    ForEach(visibleEntries) { entry in
                        NavigationLink {
                            WikiDetailView(entry: entry, updated: store.doc?.updated)
                        } label: {
                            WikiRow(entry: entry)
                        }
                    }
                }
            }

            if let updated = store.doc?.updated {
                Section {
                    Text("条目为社区整理的攻略参考，非官方文档；具体数值与解锁条件以游戏内当前版本为准。更新于 \(updated)")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .listStyle(.insetGrouped)
    }

    private func chip(title: String, isOn: Bool, action: @escaping () -> Void) -> some View {
        Button {
            withAnimation(.snappy(duration: 0.2)) { action() }
        } label: {
            Text(title)
                .font(.subheadline.weight(.medium))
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
}

/// 左上角的游戏切换菜单（当前仅 SimCity BuildIt，后续新增游戏在此追加）。
private struct WikiSwitchMenu: View {
    var body: some View {
        Menu {
            Button {
            } label: {
                Label("SimCity BuildIt", systemImage: "building.2")
            }
        } label: {
            HStack(spacing: 5) {
                Image(systemName: "gamecontroller")
                    .font(.system(size: 15, weight: .semibold))
                Text("SimCity BuildIt")
                    .font(.headline)
                    .lineLimit(1)
                Image(systemName: "chevron.down")
                    .font(.system(size: 11, weight: .semibold))
            }
            .foregroundStyle(.primary)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

private struct WikiRow: View {
    let entry: WikiEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(entry.title)
                .font(.headline)
            if let en = entry.titleEn, !en.isEmpty {
                Text(en)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Text(entry.summary)
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Text(entry.displayCategory)
                .font(.caption.weight(.medium))
                .foregroundStyle(Color.accentColor)
                .padding(.horizontal, 7)
                .padding(.vertical, 2)
                .background(Color.accentColor.opacity(0.12), in: Capsule())
        }
        .padding(.vertical, 3)
    }
}

private struct WikiDetailView: View {
    let entry: WikiEntry
    let updated: String?

    var body: some View {
        List {
            Section {
                if let en = entry.titleEn, !en.isEmpty {
                    LabeledContent("英文名", value: en)
                }
                LabeledContent("分类", value: entry.displayCategory)
                LabeledContent("摘要", value: entry.summary)
            }

            Section("正文") {
                ForEach(entry.body, id: \.self) { paragraph in
                    Text(paragraph)
                        .font(.body)
                }
            }

            if !entry.displayTags.isEmpty {
                Section("标签") {
                    Text(entry.displayTags.map { "#\($0)" }.joined(separator: "  "))
                        .font(.subheadline)
                        .foregroundStyle(Color.accentColor)
                }
            }

            if let updated {
                Section {
                    Text("攻略为社区整理，仅供参考；数据更新于 \(updated)，以游戏内当前版本为准。")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .navigationTitle(entry.title)
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// 应用内 Safari：系统原生 SFSafariViewController，页面内呈现、带完整工具栏。
struct InAppSafariView: UIViewControllerRepresentable {
    let url: URL

    func makeUIViewController(context: Context) -> SFSafariViewController {
        let config = SFSafariViewController.Configuration()
        config.entersReaderIfAvailable = false
        config.barCollapsingEnabled = true
        let controller = SFSafariViewController(url: url, configuration: config)
        controller.preferredControlTintColor = UIColor(named: "AccentColor") ?? .systemBlue
        controller.dismissButtonStyle = .close
        return controller
    }

    func updateUIViewController(_ controller: SFSafariViewController, context: Context) {}
}
