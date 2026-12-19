import Foundation

/// 把網址列裡輸入的文字變成要開啟的網址：看起來像網址就直接開，否則交給搜尋引擎。
enum URLInput {
    /// 可以直接開啟的網址開頭；tel:、mailto: 等由系統的 App 開啟。
    private static let directSchemes: Set<String> = ["http", "https", "about", "mailto", "tel", "sms", "facetime"]

    static func resolve(_ raw: String, engine: SearchEngine) -> URL? {
        let text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return nil }
        if let url = explicitURL(text) { return url }
        if !text.contains(where: \.isWhitespace), let url = hostLikeURL(text) { return url }
        return engine.searchURL(for: text)
    }

    /// 已經寫明開頭的網址，例如 https://example.com、mailto:a@b.c。
    private static func explicitURL(_ text: String) -> URL? {
        guard let colon = text.firstIndex(of: ":") else { return nil }
        let scheme = text[..<colon].lowercased()
        guard directSchemes.contains(scheme) else { return nil }
        guard let url = URL(string: text) ?? encodedURL(text) else { return nil }
        if scheme == "http" || scheme == "https" {
            guard let host = url.host, !host.isEmpty else { return nil }
        }
        return url
    }

    /// 沒有開頭的網址，例如 example.com/path、localhost:3000、192.168.1.1。
    private static func hostLikeURL(_ text: String) -> URL? {
        let hostPart = text.split(whereSeparator: { "/?#".contains($0) }).first.map(String.init) ?? text
        let hostOnly = hostPart.split(separator: ":").first.map(String.init)?.lowercased() ?? hostPart
        guard isPlausibleHost(hostOnly) else { return nil }

        let local = hostOnly == "localhost" || hostOnly.hasSuffix(".local") || isIPv4(hostOnly)
        let candidate = (local ? "http://" : "https://") + text
        // 主機名稱被百分比編碼（例如中文網域）時不當網址，改用搜尋。
        guard let url = URL(string: candidate) ?? encodedURL(candidate),
              let host = url.host, !host.contains("%") else { return nil }
        return url
    }

    private static func isPlausibleHost(_ host: String) -> Bool {
        if host == "localhost" || isIPv4(host) { return true }
        let labels = host.split(separator: ".", omittingEmptySubsequences: false)
        guard labels.count >= 2, labels.allSatisfy({ !$0.isEmpty }) else { return false }
        let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "-"))
        for label in labels where label.unicodeScalars.contains(where: { !allowed.contains($0) }) {
            return false
        }
        // 頂層網域至少兩個字母，避免把「3.14」當成網址。
        guard let tld = labels.last, tld.count >= 2, tld.allSatisfy(\.isLetter) else { return false }
        return true
    }

    private static func isIPv4(_ host: String) -> Bool {
        let parts = host.split(separator: ".", omittingEmptySubsequences: false)
        return parts.count == 4 && parts.allSatisfy { part in
            guard let n = Int(part), part.allSatisfy(\.isNumber) else { return false }
            return (0...255).contains(n)
        }
    }

    private static func encodedURL(_ text: String) -> URL? {
        var allowed = CharacterSet.urlFragmentAllowed
        allowed.insert(charactersIn: "#%")
        return text.addingPercentEncoding(withAllowedCharacters: allowed).flatMap(URL.init(string:))
    }
}
