import SwiftUI
import WebKit

/// 内置浏览器：只在 WKWebView 内加载 http/https，拦截外部 scheme，避免拉起其他 App。
struct BrowserView: UIViewRepresentable {
    let url: URL

    func makeUIView(context: Context) -> WKWebView {
        let webView = WKWebView()
        webView.navigationDelegate = context.coordinator
        webView.load(URLRequest(url: url))
        return webView
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {}

    func makeCoordinator() -> Coordinator { Coordinator() }

    final class Coordinator: NSObject, WKNavigationDelegate {
        func webView(
            _ webView: WKWebView,
            decidePolicyFor navigationAction: WKNavigationAction,
            decisionHandler: @escaping (WKNavigationActionPolicy) -> Void
        ) {
            let scheme = navigationAction.request.url?.scheme?.lowercased() ?? ""
            if scheme == "http" || scheme == "https" {
                decisionHandler(.allow)
            } else {
                // market / 微信 / 小红书 / B站 / 淘宝等外部 scheme 一律拦截
                decisionHandler(.cancel)
            }
        }
    }
}

struct BrowserScreen: View {
    let urlString: String
    let onBack: () -> Void

    private var host: String {
        URL(string: urlString)?.host ?? urlString
    }

    var body: some View {
        NavigationStack {
            Group {
                if let url = URL(string: urlString),
                   url.scheme == "http" || url.scheme == "https" {
                    BrowserView(url: url)
                } else {
                    ContentUnavailableView("链接无法在内置浏览器打开", systemImage: "link")
                }
            }
            .navigationTitle(host)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button { onBack() } label: {
                        Image(systemName: "chevron.left")
                    }
                }
            }
        }
    }
}
