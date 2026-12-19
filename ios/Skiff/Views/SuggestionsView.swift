import SwiftUI

/// 編輯網址列時，從書籤與歷史記錄找出符合的網頁。
struct SuggestionsView: View {
    let query: String
    let onSelect: (URL) -> Void
    let onSearch: (String) -> Void

    @Environment(LibraryStore.self) private var library
    @AppStorage(AppSettings.Keys.searchEngine) private var engine: SearchEngine = .google

    private var trimmed: String { query.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        List {
            if !trimmed.isEmpty {
                Button { onSearch(trimmed) } label: {
                    Label {
                        Text("以 \(engine.displayName) 搜尋「\(trimmed)」").lineLimit(2)
                    } icon: {
                        Image(systemName: "magnifyingglass")
                    }
                }
                let matches = library.suggestions(for: trimmed)
                if !matches.isEmpty {
                    Section("書籤與歷史記錄") {
                        ForEach(matches) { match in
                            Button { onSelect(match.url) } label: {
                                SuggestionRow(title: match.title, url: match.url,
                                              systemImage: match.isBookmark ? "star" : "clock")
                            }
                        }
                    }
                }
            } else if !library.bookmarks.isEmpty {
                Section("書籤") {
                    ForEach(library.bookmarks.prefix(12)) { bookmark in
                        Button { onSelect(bookmark.url) } label: {
                            SuggestionRow(title: bookmark.title, url: bookmark.url, systemImage: "star")
                        }
                    }
                }
            }
        }
        .listStyle(.insetGrouped)
        .scrollDismissesKeyboard(.immediately)
        .tint(.primary)
    }
}

private struct SuggestionRow: View {
    let title: String
    let url: URL
    let systemImage: String

    var body: some View {
        Label {
            VStack(alignment: .leading, spacing: 2) {
                Text(title.isEmpty ? (url.host() ?? url.absoluteString) : title).lineLimit(1)
                Text(url.absoluteString).font(.caption).foregroundStyle(.secondary).lineLimit(1)
            }
        } icon: {
            Image(systemName: systemImage).foregroundStyle(.secondary)
        }
    }
}
