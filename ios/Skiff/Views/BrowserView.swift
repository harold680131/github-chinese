import SwiftUI
import UIKit

/// 主畫面：上方是網頁，下方是網址列與工具列（單手好按）。
struct BrowserView: View {
    @Environment(BrowserStore.self) private var store
    @Environment(LibraryStore.self) private var library
    @Environment(\.colorScheme) private var colorScheme

    @State private var addressText = ""
    @FocusState private var addressFocused: Bool
    @State private var showTabs = false
    @State private var showLibrary = false
    @State private var showSettings = false

    var body: some View {
        VStack(spacing: 0) {
            content
            if let tab = store.current {
                bottomBar(tab)
            }
        }
        .overlay(alignment: .top) { toastView }
        .animation(.spring(duration: 0.35), value: store.toast)
        .fullScreenCover(isPresented: $showTabs) { TabSwitcherView() }
        .sheet(isPresented: $showLibrary) { LibraryView() }
        .sheet(isPresented: $showSettings) { SettingsView() }
        .onChange(of: store.currentID) { addressFocused = false }
    }

    // MARK: 網頁區

    @ViewBuilder
    private var content: some View {
        ZStack {
            Color(.systemBackground)
            if let tab = store.current {
                WebViewContainer(tab: tab)
                if tab.showsStartPage {
                    StartPageView(tab: tab)
                }
                if let error = tab.loadError {
                    LoadErrorView(error: error) { tab.retry() }
                }
                if addressFocused {
                    SuggestionsView(query: addressText) { url in
                        addressFocused = false
                        store.open(url)
                    } onSearch: { query in
                        submit(query)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: 底部列

    private func bottomBar(_ tab: BrowserTab) -> some View {
        VStack(spacing: 6) {
            HStack(spacing: 10) {
                AddressBar(tab: tab, text: $addressText, focused: $addressFocused, onSubmit: submit)
                if addressFocused {
                    Button("取消") { addressFocused = false }
                        .transition(.move(edge: .trailing).combined(with: .opacity))
                } else {
                    pageMenu(tab)
                }
            }
            if !addressFocused {
                toolbar(tab)
            }
        }
        .padding(.horizontal, 12)
        .padding(.top, 8)
        .padding(.bottom, 2)
        .background(.bar)
        .environment(\.colorScheme, tab.isPrivate ? .dark : colorScheme)
        .animation(.easeInOut(duration: 0.2), value: addressFocused)
    }

    private func toolbar(_ tab: BrowserTab) -> some View {
        HStack {
            Button { tab.webView.goBack() } label: { Image(systemName: "chevron.backward") }
                .disabled(!tab.canGoBack)
                .accessibilityLabel("上一頁")
            Spacer()
            Button { tab.webView.goForward() } label: { Image(systemName: "chevron.forward") }
                .disabled(!tab.canGoForward)
                .accessibilityLabel("下一頁")
            Spacer()
            if let url = tab.url {
                ShareLink(item: url) { Image(systemName: "square.and.arrow.up") }
                    .accessibilityLabel("分享")
            } else {
                Image(systemName: "square.and.arrow.up").foregroundStyle(.tertiary)
            }
            Spacer()
            Button { showLibrary = true } label: { Image(systemName: "book") }
                .accessibilityLabel("書籤與歷史記錄")
            Spacer()
            Menu {
                Button("新增分頁", systemImage: "plus.square.on.square") { store.newTab() }
                Button("新增無痕分頁", systemImage: "hand.raised") { store.newTab(isPrivate: true) }
                Divider()
                Button("關閉此分頁", systemImage: "xmark", role: .destructive) { store.close(tab) }
            } label: {
                TabCountIcon(count: tab.isPrivate ? store.privateTabs.count : store.normalTabs.count)
            } primaryAction: {
                openTabs()
            }
            .accessibilityLabel("分頁")
        }
        .font(.title3)
        .frame(height: 40)
        .padding(.horizontal, 8)
    }

    private func pageMenu(_ tab: BrowserTab) -> some View {
        let bookmarked = library.isBookmarked(tab.url)
        return Menu {
            if let url = tab.url {
                Button(bookmarked ? "移除書籤" : "加入書籤", systemImage: bookmarked ? "star.slash" : "star") {
                    library.toggleBookmark(url: url, title: tab.title)
                    store.showToast(bookmarked ? "已移除書籤" : "已加入書籤")
                }
                Button("在頁面中尋找", systemImage: "doc.text.magnifyingglass") {
                    tab.webView.findInteraction?.presentFindNavigator(showingReplace: false)
                }
                Button(tab.prefersDesktopSite ? "要求行動版網站" : "要求桌面版網站",
                       systemImage: tab.prefersDesktopSite ? "iphone" : "desktopcomputer") {
                    tab.toggleDesktopSite()
                }
                Button("拷貝連結", systemImage: "doc.on.doc") {
                    UIPasteboard.general.url = url
                    store.showToast("已拷貝連結")
                }
                Divider()
            }
            Button("設定", systemImage: "gearshape") { showSettings = true }
        } label: {
            Image(systemName: "ellipsis.circle")
                .font(.title3)
                .frame(width: 36, height: 44)
        }
        .accessibilityLabel("更多")
    }

    // MARK: 提示

    @ViewBuilder
    private var toastView: some View {
        if let message = store.toast {
            Text(message)
                .font(.subheadline.weight(.medium))
                .multilineTextAlignment(.center)
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .background(.regularMaterial, in: Capsule())
                .shadow(color: .black.opacity(0.12), radius: 8, y: 2)
                .padding(.top, 8)
                .padding(.horizontal, 24)
                .transition(.move(edge: .top).combined(with: .opacity))
        }
    }

    // MARK: 動作

    private func submit(_ text: String) {
        addressFocused = false
        store.load(input: text)
    }

    private func openTabs() {
        addressFocused = false
        store.current?.captureSnapshot()
        showTabs = true
    }
}

/// 工具列上顯示分頁數量的方框。
private struct TabCountIcon: View {
    let count: Int

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 5, style: .continuous)
                .strokeBorder(lineWidth: 1.8)
                .frame(width: 22, height: 22)
            Text(count > 99 ? "∞" : "\(count)")
                .font(.system(size: 11, weight: .bold, design: .rounded))
        }
    }
}

/// 網頁打不開時蓋在網頁上的說明與「重試」。
private struct LoadErrorView: View {
    let error: BrowserTab.LoadError
    let retry: () -> Void

    var body: some View {
        ContentUnavailableView {
            Label("無法開啟此網頁", systemImage: "wifi.exclamationmark")
        } description: {
            VStack(spacing: 6) {
                Text(error.message)
                if let host = error.url?.host() {
                    Text(host).font(.footnote).foregroundStyle(.secondary)
                }
            }
        } actions: {
            Button("重試", action: retry)
                .buttonStyle(.borderedProminent)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(.systemBackground))
    }
}
