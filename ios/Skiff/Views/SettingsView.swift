import SwiftUI
import WebKit

struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(LibraryStore.self) private var library
    @Environment(BrowserStore.self) private var store

    @AppStorage(AppSettings.Keys.searchEngine) private var engine: SearchEngine = .google
    @AppStorage(AppSettings.Keys.homepage) private var homepage = ""
    @AppStorage(AppSettings.Keys.blockPopups) private var blockPopups = true

    @State private var confirmClearHistory = false
    @State private var confirmClearData = false

    private var version: String {
        let info = Bundle.main.infoDictionary
        let short = info?["CFBundleShortVersionString"] as? String ?? "1.0"
        let build = info?["CFBundleVersion"] as? String ?? "1"
        return "\(short)（\(build)）"
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("搜尋") {
                    Picker("搜尋引擎", selection: $engine) {
                        ForEach(SearchEngine.allCases) { Text($0.displayName).tag($0) }
                    }
                }

                Section {
                    TextField("留空則顯示起始頁", text: $homepage)
                        .keyboardType(.URL)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    Toggle("封鎖彈出式視窗", isOn: $blockPopups)
                } header: {
                    Text("一般")
                } footer: {
                    Text("首頁是新分頁一開啟就載入的網頁。封鎖彈出式視窗對之後開啟的分頁生效；你點連結開的新分頁不受影響。")
                }

                Section {
                    Button("清除歷史記錄…", role: .destructive) { confirmClearHistory = true }
                        .disabled(library.history.isEmpty)
                    Button("清除 Cookie 與網站資料…", role: .destructive) { confirmClearData = true }
                } header: {
                    Text("隱私")
                } footer: {
                    Text("清除網站資料後，你在各網站的登入狀態會被登出。")
                }

                Section("關於") {
                    LabeledContent("版本", value: version)
                    LabeledContent("瀏覽器核心", value: "WebKit")
                }
            }
            .navigationTitle("設定")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") { dismiss() }
                }
            }
            .confirmationDialog("清除全部歷史記錄？", isPresented: $confirmClearHistory, titleVisibility: .visible) {
                Button("清除歷史記錄", role: .destructive) {
                    library.clearHistory()
                    store.showToast("已清除歷史記錄")
                }
            }
            .confirmationDialog("清除所有 Cookie 與網站資料？", isPresented: $confirmClearData, titleVisibility: .visible) {
                Button("清除網站資料", role: .destructive) {
                    Task {
                        await WKWebsiteDataStore.default().removeData(
                            ofTypes: WKWebsiteDataStore.allWebsiteDataTypes(), modifiedSince: .distantPast)
                        store.showToast("已清除 Cookie 與網站資料")
                    }
                }
            }
        }
    }
}
