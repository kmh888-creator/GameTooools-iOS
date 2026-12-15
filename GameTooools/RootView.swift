import SwiftUI

/// 底部胶囊栏的一项（后续加工具只需往 tabs 里加一条）
struct ToolTab: Identifiable, Hashable {
    let id: String
    let title: String
    let systemImage: String
}

struct RootView: View {
    @StateObject private var store = PriceStore()
    @StateObject private var catalogStore = CatalogStore()
    @StateObject private var wikiStore = WikiStore()
    @State private var selection = "price"
    @State private var gameMode: GameMode = .custom

    private let tabs: [ToolTab] = [
        ToolTab(id: "price", title: "物价", systemImage: "tag"),
        ToolTab(id: "wiki", title: "百科攻略", systemImage: "book")
    ]

    var body: some View {
        NavigationStack {
            if selection == "wiki" {
                WikiView(store: wikiStore)
            } else {
                switch gameMode {
                case .custom:
                    PriceListView(store: store) { mode in
                        gameMode = mode
                    }
                case .simcity:
                    CatalogView(store: catalogStore) { mode in
                        gameMode = mode
                    }
                }
            }
        }
        .background(Color(.systemGroupedBackground))
        .safeAreaInset(edge: .bottom, spacing: 0) {
            CapsuleTabBar(tabs: tabs, selection: $selection)
        }
        .tint(.accentColor)
    }
}

#Preview {
    RootView()
}
