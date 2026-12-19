import Observation
import UIKit
import WebKit

/// 一個分頁：自己的 WKWebView，以及畫面要顯示的狀態（標題、網址、進度…）。
@MainActor
@Observable
final class BrowserTab: Identifiable {
    struct LoadError: Equatable {
        var message: String
        var url: URL? = nil
    }

    let id = UUID()
    let isPrivate: Bool
    let webView: WKWebView
    let delegate: WebDelegate
    @ObservationIgnored weak var store: BrowserStore? = nil

    var title = ""
    var url: URL? = nil
    var estimatedProgress: Double = 0
    var isLoading = false
    var canGoBack = false
    var canGoForward = false
    var hasOnlySecureContent = false
    var prefersDesktopSite = false
    var loadError: LoadError? = nil
    var snapshot: UIImage? = nil
    /// 上次關閉 App 時開著、這次還沒載入的網址；切到這個分頁時才載入。
    var pendingURL: URL? = nil

    @ObservationIgnored private var observations: [NSKeyValueObservation] = []

    init(configuration: WKWebViewConfiguration, isPrivate: Bool) {
        self.isPrivate = isPrivate
        let webView = WKWebView(frame: .zero, configuration: configuration)
        webView.allowsBackForwardNavigationGestures = true
        webView.allowsLinkPreview = true
        webView.isFindInteractionEnabled = true
        #if DEBUG
        webView.isInspectable = true
        #endif
        self.webView = webView
        self.delegate = WebDelegate()

        delegate.tab = self
        webView.navigationDelegate = delegate
        webView.uiDelegate = delegate

        let refresh = UIRefreshControl()
        refresh.addAction(UIAction { [weak webView] action in
            if webView?.url == nil {
                (action.sender as? UIRefreshControl)?.endRefreshing()
            } else {
                webView?.reload()
            }
        }, for: .valueChanged)
        webView.scrollView.refreshControl = refresh

        observe()
    }

    // MARK: 顯示用

    var displayURL: URL? { url ?? pendingURL }

    var displayTitle: String {
        if !title.isEmpty { return title }
        if let host = displayURL?.host() { return host }
        return isPrivate ? "無痕分頁" : "起始頁"
    }

    var showsStartPage: Bool { url == nil && pendingURL == nil && !isLoading }

    var isSecure: Bool { url?.scheme == "https" && hasOnlySecureContent }

    // MARK: 操作

    func load(_ url: URL) {
        pendingURL = nil
        loadError = nil
        webView.load(URLRequest(url: url))
    }

    func loadPendingIfNeeded() {
        if let pendingURL { load(pendingURL) }
    }

    func retry() {
        guard let target = loadError?.url ?? url else { return }
        load(target)
    }

    func toggleDesktopSite() {
        prefersDesktopSite.toggle()
        // 重新發出請求，網站才會依新的模式回傳版面。
        if let url { load(url) }
    }

    func captureSnapshot() {
        guard !showsStartPage, webView.window != nil else { return }
        let configuration = WKSnapshotConfiguration()
        configuration.snapshotWidth = 360
        webView.takeSnapshot(with: configuration) { [weak self] image, _ in
            MainActor.assumeIsolated {
                if let image { self?.snapshot = image }
            }
        }
    }

    // MARK: 狀態同步

    private func observe() {
        observations = [
            watch(\.title),
            watch(\.url),
            watch(\.estimatedProgress),
            watch(\.isLoading),
            watch(\.canGoBack),
            watch(\.canGoForward),
            watch(\.hasOnlySecureContent),
        ]
    }

    /// WebKit 在主執行緒回報屬性變化。
    private func watch<Value>(_ keyPath: KeyPath<WKWebView, Value>) -> NSKeyValueObservation {
        webView.observe(keyPath) { [weak self] _, _ in
            MainActor.assumeIsolated { self?.syncState() }
        }
    }

    private func syncState() {
        let newTitle = webView.title ?? ""
        if newTitle != title, !(newTitle.isEmpty && webView.url == nil) { title = newTitle }
        if webView.url != url { url = webView.url }
        if webView.estimatedProgress != estimatedProgress { estimatedProgress = webView.estimatedProgress }
        if webView.isLoading != isLoading { isLoading = webView.isLoading }
        if webView.canGoBack != canGoBack { canGoBack = webView.canGoBack }
        if webView.canGoForward != canGoForward { canGoForward = webView.canGoForward }
        if webView.hasOnlySecureContent != hasOnlySecureContent { hasOnlySecureContent = webView.hasOnlySecureContent }
    }
}
