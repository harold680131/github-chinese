import QuickLook
import SwiftUI
import UIKit

/// 書籤、歷史記錄、下載。
struct LibraryView: View {
    enum Section: String, CaseIterable, Identifiable {
        case bookmarks = "書籤"
        case history = "歷史記錄"
        case downloads = "下載"
        var id: String { rawValue }
    }

    @Environment(\.dismiss) private var dismiss
    @State private var section: Section = .bookmarks

    var body: some View {
        NavigationStack {
            Group {
                switch section {
                case .bookmarks: BookmarksList()
                case .history: HistoryList()
                case .downloads: DownloadsList()
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    Picker("類別", selection: $section) {
                        ForEach(Section.allCases) { Text($0.rawValue).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    .frame(width: 260)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") { dismiss() }
                }
            }
        }
    }
}

// MARK: - 書籤

private struct BookmarksList: View {
    @Environment(LibraryStore.self) private var library
    @Environment(BrowserStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var renaming: Bookmark?
    @State private var newTitle = ""

    var body: some View {
        List {
            ForEach(library.bookmarks) { bookmark in
                Button {
                    store.open(bookmark.url)
                    dismiss()
                } label: {
                    LibraryRow(title: bookmark.title, url: bookmark.url)
                }
                .swipeActions(edge: .trailing) {
                    Button("刪除", role: .destructive) { library.remove(bookmark) }
                    Button("重新命名") {
                        newTitle = bookmark.title
                        renaming = bookmark
                    }
                    .tint(.orange)
                }
                .contextMenu {
                    Button("在新分頁開啟", systemImage: "plus.square.on.square") {
                        store.open(bookmark.url, inNewTab: true)
                        dismiss()
                    }
                    Button("拷貝連結", systemImage: "doc.on.doc") { UIPasteboard.general.url = bookmark.url }
                    ShareLink(item: bookmark.url) { Label("分享", systemImage: "square.and.arrow.up") }
                }
            }
            .onDelete { library.removeBookmarks(atOffsets: $0) }
            .onMove { library.moveBookmarks(fromOffsets: $0, toOffset: $1) }
        }
        .tint(.primary)
        .overlay {
            if library.bookmarks.isEmpty {
                ContentUnavailableView("沒有書籤", systemImage: "star",
                                       description: Text("在網頁上點「⋯」再點「加入書籤」。"))
            }
        }
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                if !library.bookmarks.isEmpty { EditButton() }
            }
        }
        .alert("重新命名書籤", isPresented: Binding(get: { renaming != nil }, set: { if !$0 { renaming = nil } })) {
            TextField("名稱", text: $newTitle)
            Button("取消", role: .cancel) { renaming = nil }
            Button("儲存") {
                if let renaming { library.rename(renaming, to: newTitle) }
                renaming = nil
            }
        }
    }
}

// MARK: - 歷史記錄

private struct HistoryList: View {
    @Environment(LibraryStore.self) private var library
    @Environment(BrowserStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var query = ""
    @State private var confirmClear = false

    private struct DaySection: Identifiable {
        var day: Date
        var entries: [HistoryEntry]
        var id: Date { day }
    }

    private var sections: [DaySection] {
        let filtered = query.isEmpty ? library.history : library.history.filter {
            $0.title.localizedCaseInsensitiveContains(query) || $0.url.absoluteString.localizedCaseInsensitiveContains(query)
        }
        let calendar = Calendar.current
        let groups = Dictionary(grouping: filtered) { calendar.startOfDay(for: $0.visited) }
        return groups.keys.sorted(by: >).map { day in
            DaySection(day: day, entries: groups[day, default: []].sorted { $0.visited > $1.visited })
        }
    }

    var body: some View {
        List {
            ForEach(sections) { section in
                SwiftUI.Section(dayTitle(section.day)) {
                    ForEach(section.entries) { entry in
                        Button {
                            store.open(entry.url)
                            dismiss()
                        } label: {
                            LibraryRow(title: entry.title, url: entry.url,
                                       detail: entry.visited.formatted(date: .omitted, time: .shortened))
                        }
                        .swipeActions { Button("刪除", role: .destructive) { library.remove(entry) } }
                        .contextMenu {
                            Button("在新分頁開啟", systemImage: "plus.square.on.square") {
                                store.open(entry.url, inNewTab: true)
                                dismiss()
                            }
                            Button("拷貝連結", systemImage: "doc.on.doc") { UIPasteboard.general.url = entry.url }
                        }
                    }
                }
            }
        }
        .tint(.primary)
        .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: "搜尋歷史記錄")
        .overlay {
            if library.history.isEmpty {
                ContentUnavailableView("沒有歷史記錄", systemImage: "clock",
                                       description: Text("你瀏覽過的網頁會列在這裡；無痕分頁不會記錄。"))
            } else if sections.isEmpty {
                ContentUnavailableView.search(text: query)
            }
        }
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("清除…") { confirmClear = true }
                    .disabled(library.history.isEmpty)
            }
        }
        .confirmationDialog("要清除哪段時間的歷史記錄？", isPresented: $confirmClear, titleVisibility: .visible) {
            Button("最近一小時", role: .destructive) { library.clearHistory(since: Date().addingTimeInterval(-3600)) }
            Button("今天", role: .destructive) { library.clearHistory(since: Calendar.current.startOfDay(for: Date())) }
            Button("全部", role: .destructive) { library.clearHistory() }
        }
    }

    private func dayTitle(_ day: Date) -> String {
        let calendar = Calendar.current
        if calendar.isDateInToday(day) { return "今天" }
        if calendar.isDateInYesterday(day) { return "昨天" }
        return day.formatted(.dateTime.year().month().day().weekday(.wide))
    }
}

// MARK: - 下載

private struct DownloadsList: View {
    @State private var items: [Downloads.Item] = []
    @State private var previewURL: URL?

    var body: some View {
        List {
            ForEach(items) { item in
                Button { previewURL = item.url } label: {
                    HStack(spacing: 12) {
                        Image(systemName: icon(for: item.url))
                            .font(.title2)
                            .foregroundStyle(Color.accentColor)
                            .frame(width: 32)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(item.name).lineLimit(2)
                            Text("\(item.size.formatted(.byteCount(style: .file))) · \(item.modified.formatted(date: .abbreviated, time: .shortened))")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                .swipeActions { Button("刪除", role: .destructive) { delete(item) } }
                .contextMenu {
                    ShareLink(item: item.url) { Label("分享", systemImage: "square.and.arrow.up") }
                    Button("刪除", systemImage: "trash", role: .destructive) { delete(item) }
                }
            }
        }
        .tint(.primary)
        .overlay {
            if items.isEmpty {
                ContentUnavailableView("沒有下載的檔案", systemImage: "arrow.down.circle",
                                       description: Text("下載的檔案也會出現在「檔案」App 的「我的 iPhone › 輕舟 › 下載」。"))
            }
        }
        .quickLookPreview($previewURL, in: items.map(\.url))
        .onAppear { items = Downloads.list() }
        .refreshable { items = Downloads.list() }
    }

    private func delete(_ item: Downloads.Item) {
        try? FileManager.default.removeItem(at: item.url)
        items = Downloads.list()
    }

    private func icon(for url: URL) -> String {
        switch url.pathExtension.lowercased() {
        case "pdf": "doc.richtext"
        case "jpg", "jpeg", "png", "gif", "heic", "webp": "photo"
        case "mp4", "mov", "m4v": "film"
        case "mp3", "m4a", "wav", "aac": "music.note"
        case "zip", "gz", "tar", "rar", "7z": "doc.zipper"
        default: "doc"
        }
    }
}

// MARK: - 共用

private struct LibraryRow: View {
    let title: String
    let url: URL
    var detail: String?

    var body: some View {
        HStack(spacing: 12) {
            SiteBadge(url: url, title: title, size: 30)
            VStack(alignment: .leading, spacing: 2) {
                Text(title.isEmpty ? (url.host() ?? url.absoluteString) : title).lineLimit(1)
                Text(url.host() ?? url.absoluteString).font(.caption).foregroundStyle(.secondary).lineLimit(1)
            }
            Spacer(minLength: 0)
            if let detail {
                Text(detail).font(.caption).foregroundStyle(.secondary)
            }
        }
    }
}
