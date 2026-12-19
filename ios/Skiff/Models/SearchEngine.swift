import Foundation

/// 網址列可選用的搜尋引擎。
enum SearchEngine: String, CaseIterable, Identifiable, Codable {
    case google
    case bing
    case duckDuckGo
    case ecosia

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .google: "Google"
        case .bing: "Bing"
        case .duckDuckGo: "DuckDuckGo"
        case .ecosia: "Ecosia"
        }
    }

    private var base: String {
        switch self {
        case .google: "https://www.google.com/search"
        case .bing: "https://www.bing.com/search"
        case .duckDuckGo: "https://duckduckgo.com/"
        case .ecosia: "https://www.ecosia.org/search"
        }
    }

    /// 「+」「&」「=」「#」「?」也要編碼，否則搜尋「c++」會變成搜尋「c」。
    private static let queryAllowed: CharacterSet = {
        var set = CharacterSet.urlQueryAllowed
        set.remove(charactersIn: "+&=#?")
        return set
    }()

    func searchURL(for query: String) -> URL? {
        guard let encoded = query.addingPercentEncoding(withAllowedCharacters: Self.queryAllowed) else {
            return nil
        }
        return URL(string: "\(base)?q=\(encoded)")
    }
}
