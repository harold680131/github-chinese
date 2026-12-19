import Foundation
import Observation
import WebKit

/// 所有分頁、目前的分頁，以及開關分頁、記住上次開著哪些分頁。
@MainActor
@Observable
final class BrowserStore {
    private(set) var tabs: [BrowserTab] = []
    private(set) var currentID: BrowserTab.ID? = nil
    private(set) var toast: String? = nil

    let library: LibraryStore
    /// 無痕分頁共用一個不寫入磁碟的資料區；最後一個無痕分頁關掉時就丟掉。
    @ObservationIgnored private var privateDataStore: WKWebsiteDataStore? = nil

    private static let sessionKey = "session"

    init(library: LibraryStore) {
        self.library = library
        restoreSession()
        if tabs.isEmpty { newTab() }
    }

    var current: BrowserTab? { tabs.first { $0.id == currentID } }
    var normalTabs: [BrowserTab] { tabs.filter { !$0.isPrivate } }
    var privateTabs: [BrowserTab] { tabs.filter(\.isPrivate) }

    // MARK: 開分頁

    private func makeConfiguration(isPrivate: Bool) -> WKWebViewConfiguration {
        let configuration = WKWebViewConfiguration()
        if isPrivate {
            let store = privateDataStore ?? .nonPersistent()
            privateDataStore = store
            configuration.websiteDataStore = store
        } else {
            configuration.websiteDataStore = .default()
        }
        configuration.allowsInlineMediaPlayback = true
        configuration.preferences.javaScriptCanOpenWindowsAutomatically = !AppSettings.blockPopups
        configuration.preferences.isFraudulentWebsiteWarningEnabled = true
        // 讓網站把這個 App 當成一般的行動版 Safari，不會跳出「請改用其他瀏覽器」。
        configuration.applicationNameForUserAgent = "Version/18.0 Mobile/15E148 Safari/604.1"
        return configuration
    }

    @discardableResult
    func newTab(isPrivate: Bool = false, url: URL? = nil) -> BrowserTab {
        let tab = BrowserTab(configuration: makeConfiguration(isPrivate: isPrivate), isPrivate: isPrivate)
        insert(tab, after: current)
        if let url {
            tab.load(url)
        } else if !isPrivate, let home = AppSettings.homepageURL {
            tab.load(home)
        }
        select(tab)
        return tab
    }

    /// 網頁用 target="_blank" 或 window.open 開的新視窗：WebKit 會把網頁載入回傳的 WKWebView。
    func openChildTab(configuration: WKWebViewConfiguration, from parent: BrowserTab) -> BrowserTab {
        let tab = BrowserTab(configuration: configuration, isPrivate: parent.isPrivate)
        insert(tab, after: parent)
        select(tab)
        return tab
    }

    private func insert(_ tab: BrowserTab, after anchor: BrowserTab?) {
        tab.store = self
        if let anchor, let index = tabs.firstIndex(where: { $0.id == anchor.id }) {
            tabs.insert(tab, at: index + 1)
        } else {
            tabs.append(tab)
        }
    }

    func select(_ tab: BrowserTab) {
        currentID = tab.id
        tab.loadPendingIfNeeded()
    }

    // MARK: 關分頁

    func close(_ tab: BrowserTab) {
        guard let index = tabs.firstIndex(where: { $0.id == tab.id }) else { return }
        tab.webView.stopLoading()
        tab.webView.removeFromSuperview()
        tabs.remove(at: index)

        if currentID == tab.id {
            let sameKind = tabs.enumerated().filter { $0.element.isPrivate == tab.isPrivate }
            // 優先選原本位置附近、同一種（一般或無痕）的分頁。
            let neighbor = sameKind.last(where: { $0.offset < index })?.element ?? sameKind.first?.element
            if let next = neighbor ?? normalTabs.last {
                select(next)
            } else {
                currentID = nil
            }
        }
        if privateTabs.isEmpty { privateDataStore = nil }
        if tabs.isEmpty || current == nil { newTab() }
    }

    func closeAll(isPrivate: Bool) {
        for tab in tabs where tab.isPrivate == isPrivate {
            tab.webView.stopLoading()
            tab.webView.removeFromSuperview()
        }
        tabs.removeAll { $0.isPrivate == isPrivate }
        if isPrivate { privateDataStore = nil }
        if let next = normalTabs.last {
            select(next)
        } else {
            currentID = nil
            newTab()
        }
    }

    // MARK: 載入

    /// 網址列送出：像網址就開網址，否則用設定的搜尋引擎搜尋。
    func load(input: String) {
        guard let url = URLInput.resolve(input, engine: AppSettings.searchEngine) else { return }
        open(url)
    }

    func open(_ url: URL, inNewTab: Bool = false) {
        if inNewTab || current == nil {
            newTab(isPrivate: current?.isPrivate ?? false, url: url)
        } else {
            current?.load(url)
        }
    }

    func didFinishLoading(_ tab: BrowserTab) {
        guard !tab.isPrivate, let url = tab.url, url.scheme == "http" || url.scheme == "https" else { return }
        library.recordVisit(url: url, title: tab.title)
    }

    // MARK: 提示

    func showToast(_ message: String) {
        toast = message
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(2.5))
            if self?.toast == message { self?.toast = nil }
        }
    }

    // MARK: 記住分頁（無痕分頁不記）

    private struct SessionItem: Codable {
        var url: URL?
        var title: String
    }

    private struct Session: Codable {
        var items: [SessionItem]
        var selected: Int
    }

    func saveSession() {
        let normal = normalTabs
        let items = normal.map { SessionItem(url: $0.displayURL, title: $0.title) }
        let selected = normal.firstIndex { $0.id == currentID } ?? max(normal.count - 1, 0)
        if let data = try? JSONEncoder().encode(Session(items: items, selected: selected)) {
            UserDefaults.standard.set(data, forKey: Self.sessionKey)
        }
    }

    private func restoreSession() {
        guard let data = UserDefaults.standard.data(forKey: Self.sessionKey),
              let session = try? JSONDecoder().decode(Session.self, from: data),
              !session.items.isEmpty else { return }
        for item in session.items {
            let tab = BrowserTab(configuration: makeConfiguration(isPrivate: false), isPrivate: false)
            tab.pendingURL = item.url
            tab.title = item.title
            insert(tab, after: nil)
        }
        select(tabs[min(max(session.selected, 0), tabs.count - 1)])
    }
}
