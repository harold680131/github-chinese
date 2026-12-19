import SwiftUI

/// 新分頁的起始頁：個人收藏與最近造訪的網頁。
struct StartPageView: View {
    let tab: BrowserTab
    @Environment(LibraryStore.self) private var library
    @Environment(BrowserStore.self) private var store

    private let columns = [GridItem(.adaptive(minimum: 76, maximum: 96), spacing: 12)]

    private var recent: [HistoryEntry] {
        var seen = Set<String>()
        return library.history.filter { seen.insert($0.url.host() ?? $0.url.absoluteString).inserted }.prefix(6).map { $0 }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                if tab.isPrivate {
                    privateNotice
                }

                VStack(alignment: .leading, spacing: 14) {
                    Text("個人收藏").font(.title2.bold())
                    if library.bookmarks.isEmpty {
                        Text("在網頁上點「⋯」再點「加入書籤」，常去的網站就會出現在這裡。")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    } else {
                        LazyVGrid(columns: columns, alignment: .leading, spacing: 18) {
                            ForEach(library.bookmarks) { bookmark in
                                Button { tab.load(bookmark.url) } label: {
                                    SiteTile(title: bookmark.title, url: bookmark.url)
                                }
                                .buttonStyle(.plain)
                                .contextMenu {
                                    Button("在新分頁開啟", systemImage: "plus.square.on.square") {
                                        store.newTab(isPrivate: tab.isPrivate, url: bookmark.url)
                                    }
                                    Button("移除書籤", systemImage: "trash", role: .destructive) {
                                        library.remove(bookmark)
                                    }
                                }
                            }
                        }
                    }
                }

                if !tab.isPrivate && !recent.isEmpty {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("最近造訪").font(.title2.bold())
                        ForEach(recent) { entry in
                            Button { tab.load(entry.url) } label: {
                                HStack(spacing: 12) {
                                    SiteBadge(url: entry.url, title: entry.title, size: 34)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(entry.title.isEmpty ? (entry.url.host() ?? "") : entry.title)
                                            .lineLimit(1)
                                        Text(entry.url.host() ?? entry.url.absoluteString)
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                            .lineLimit(1)
                                    }
                                    Spacer(minLength: 0)
                                }
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
            .padding(20)
            .padding(.top, 24)
            .frame(maxWidth: 700, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
        .scrollDismissesKeyboard(.immediately)
        .background(tab.isPrivate ? Color(white: 0.1) : Color(.systemBackground))
        .modifier(PrivateColorScheme(isPrivate: tab.isPrivate))
    }

    private var privateNotice: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("無痕瀏覽", systemImage: "hand.raised.fill").font(.headline)
            Text("無痕分頁不會留下歷史記錄，關掉最後一個無痕分頁後，Cookie 與網站資料也會一併清除。書籤仍然會保留。")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}

/// 一般分頁跟隨系統的淺色或深色模式；無痕分頁固定深色。
struct PrivateColorScheme: ViewModifier {
    let isPrivate: Bool

    @ViewBuilder
    func body(content: Content) -> some View {
        if isPrivate {
            content.environment(\.colorScheme, .dark)
        } else {
            content
        }
    }
}

/// 起始頁上的網站方塊。
struct SiteTile: View {
    let title: String
    let url: URL

    var body: some View {
        VStack(spacing: 6) {
            SiteBadge(url: url, title: title, size: 60)
            Text(title.isEmpty ? (url.host() ?? "") : title)
                .font(.caption)
                .lineLimit(2)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 80)
        }
    }
}

/// 以網域第一個字與固定顏色做成的網站圖示（不必向網站另外要圖示，也不會洩漏瀏覽紀錄）。
struct SiteBadge: View {
    let url: URL
    let title: String
    let size: CGFloat

    private var host: String {
        let host = url.host() ?? url.absoluteString
        return host.hasPrefix("www.") ? String(host.dropFirst(4)) : host
    }

    private var initial: String {
        let source = host.isEmpty ? title : host
        return source.first.map { String($0).uppercased() } ?? "?"
    }

    private var tint: Color {
        let value = host.unicodeScalars.reduce(0) { ($0 &* 31 &+ Int($1.value)) & 0xFFFF }
        return Color(hue: Double(value % 360) / 360, saturation: 0.5, brightness: 0.8)
    }

    var body: some View {
        RoundedRectangle(cornerRadius: size * 0.24, style: .continuous)
            .fill(tint.gradient)
            .frame(width: size, height: size)
            .overlay {
                Text(initial)
                    .font(.system(size: size * 0.45, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white)
            }
            .accessibilityHidden(true)
    }
}
