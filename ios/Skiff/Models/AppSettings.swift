import Foundation

/// 設定存在 UserDefaults；畫面用 @AppStorage 讀寫同樣的鍵，模型從這裡讀。
enum AppSettings {
    enum Keys {
        static let searchEngine = "searchEngine"
        static let homepage = "homepage"
        static let blockPopups = "blockPopups"
    }

    static var searchEngine: SearchEngine {
        UserDefaults.standard.string(forKey: Keys.searchEngine).flatMap(SearchEngine.init(rawValue:)) ?? .google
    }

    /// 留空時新分頁顯示起始頁。
    static var homepage: String {
        UserDefaults.standard.string(forKey: Keys.homepage) ?? ""
    }

    static var homepageURL: URL? {
        URLInput.resolve(homepage, engine: searchEngine)
    }

    static var blockPopups: Bool {
        UserDefaults.standard.object(forKey: Keys.blockPopups) as? Bool ?? true
    }
}
