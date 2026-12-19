import Foundation
import Observation

struct Bookmark: Codable, Identifiable, Hashable {
    var id = UUID()
    var title: String
    var url: URL
    var created = Date()
}

/// 網址列的一則建議。
struct Suggestion: Identifiable, Hashable {
    var title: String
    var url: URL
    var isBookmark: Bool
    var id: URL { url }
}

struct HistoryEntry: Codable, Identifiable, Hashable {
    var id = UUID()
    var title: String
    var url: URL
    var visited: Date
}

/// 書籤與歷史記錄，存成 App 資料夾裡的一個 JSON 檔。無痕分頁不會寫進來。
@MainActor
@Observable
final class LibraryStore {
    private(set) var bookmarks: [Bookmark] = []
    private(set) var history: [HistoryEntry] = []

    private let fileURL: URL
    private static let historyLimit = 5000

    private struct FileContents: Codable {
        var bookmarks: [Bookmark]
        var history: [HistoryEntry]
    }

    init(folder: URL? = nil) {
        let base = folder ?? FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        try? FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)
        fileURL = base.appendingPathComponent("Library.json")
        load()
    }

    // MARK: 書籤

    func isBookmarked(_ url: URL?) -> Bool {
        guard let url else { return false }
        return bookmarks.contains { $0.url == url }
    }

    func toggleBookmark(url: URL, title: String) {
        if let index = bookmarks.firstIndex(where: { $0.url == url }) {
            bookmarks.remove(at: index)
        } else {
            let name = title.isEmpty ? (url.host() ?? url.absoluteString) : title
            bookmarks.append(Bookmark(title: name, url: url))
        }
        save()
    }

    func rename(_ bookmark: Bookmark, to title: String) {
        guard let index = bookmarks.firstIndex(where: { $0.id == bookmark.id }) else { return }
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        bookmarks[index].title = trimmed
        save()
    }

    func removeBookmarks(atOffsets offsets: IndexSet) {
        bookmarks.remove(atOffsets: offsets)
        save()
    }

    func remove(_ bookmark: Bookmark) {
        bookmarks.removeAll { $0.id == bookmark.id }
        save()
    }

    func moveBookmarks(fromOffsets source: IndexSet, toOffset destination: Int) {
        bookmarks.move(fromOffsets: source, toOffset: destination)
        save()
    }

    // MARK: 歷史記錄

    func recordVisit(url: URL, title: String) {
        if let first = history.first, first.url == url {
            history[0].title = title
            history[0].visited = Date()
        } else {
            history.insert(HistoryEntry(title: title, url: url, visited: Date()), at: 0)
            if history.count > Self.historyLimit {
                history.removeLast(history.count - Self.historyLimit)
            }
        }
        save()
    }

    func remove(_ entry: HistoryEntry) {
        history.removeAll { $0.id == entry.id }
        save()
    }

    /// since 為 nil 時清除全部。
    func clearHistory(since date: Date? = nil) {
        if let date {
            history.removeAll { $0.visited >= date }
        } else {
            history.removeAll()
        }
        save()
    }

    /// 網址列的建議：先書籤、再歷史記錄，同一個網址只出現一次。
    func suggestions(for query: String, limit: Int = 8) -> [Suggestion] {
        let q = query.trimmingCharacters(in: .whitespaces)
        guard !q.isEmpty else { return [] }
        func matches(_ title: String, _ url: URL) -> Bool {
            title.localizedCaseInsensitiveContains(q) || url.absoluteString.localizedCaseInsensitiveContains(q)
        }
        var seen = Set<URL>()
        var result: [Suggestion] = []
        for bookmark in bookmarks where matches(bookmark.title, bookmark.url) && seen.insert(bookmark.url).inserted {
            result.append(Suggestion(title: bookmark.title, url: bookmark.url, isBookmark: true))
            if result.count == limit { return result }
        }
        for entry in history where matches(entry.title, entry.url) && seen.insert(entry.url).inserted {
            result.append(Suggestion(title: entry.title, url: entry.url, isBookmark: false))
            if result.count == limit { return result }
        }
        return result
    }

    // MARK: 存檔

    private func load() {
        guard let data = try? Data(contentsOf: fileURL),
              let contents = try? JSONDecoder().decode(FileContents.self, from: data) else { return }
        bookmarks = contents.bookmarks
        history = contents.history
    }

    private func save() {
        let contents = FileContents(bookmarks: bookmarks, history: history)
        guard let data = try? JSONEncoder().encode(contents) else { return }
        try? data.write(to: fileURL, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
    }
}
