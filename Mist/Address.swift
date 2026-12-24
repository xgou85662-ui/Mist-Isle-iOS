import Foundation

enum Engine: String, CaseIterable, Identifiable {
    case duck = "DuckDuckGo", bing = "必应", google = "Google", baidu = "百度"
    var id: String { rawValue }

    func search(_ text: String) -> URL? {
        let base: String
        switch self {
        case .duck: base = "https://duckduckgo.com/"
        case .bing: base = "https://www.bing.com/search"
        case .google: base = "https://www.google.com/search"
        case .baidu: base = "https://www.baidu.com/s"
        }
        var parts = URLComponents(string: base)
        parts?.queryItems = [URLQueryItem(name: self == .baidu ? "wd" : "q", value: text)]
        if let query = parts?.percentEncodedQuery {
            parts?.percentEncodedQuery = query.replacingOccurrences(of: "+", with: "%2B")
        }
        return parts?.url
    }
}

enum Address {
    private static let tracking: Set<String> = [
        "fbclid", "gclid", "dclid", "gbraid", "wbraid", "msclkid", "yclid",
        "twclid", "ttclid", "igshid", "igsh", "mc_cid", "mc_eid", "mkt_tok",
        "vero_id", "srsltid", "_ga", "_gl", "spm", "spm_id_from", "share_source",
        "share_medium", "share_plat", "share_session_id", "vd_source", "from_source",
        "scm", "nsukey", "bd_vid", "bdsid", "oly_anon_id", "rb_clickid"
    ]

    static func clean(_ url: URL) -> URL {
        guard var parts = URLComponents(url: url, resolvingAgainstBaseURL: false),
              let raw = parts.percentEncodedQuery else { return url }
        let pairs = raw.components(separatedBy: "&")
        let names = pairs.map {
            let key = String($0.prefix { $0 != "=" })
            return (key.removingPercentEncoding ?? key).lowercased()
        }
        if names.contains(where: { ["x-amz-signature","x-goog-signature","signature","sig","oauth_signature"].contains($0) }) {
            return url
        }
        let keep = pairs.indices.filter { !names[$0].hasPrefix("utm_") && !tracking.contains(names[$0]) }
        guard keep.count != pairs.count else { return url }
        parts.percentEncodedQuery = keep.isEmpty ? nil : keep.map { pairs[$0] }.joined(separator: "&")
        return parts.url ?? url
    }

    static func web(_ url: URL) -> URL? {
        guard var parts = URLComponents(url: url, resolvingAgainstBaseURL: false),
              let scheme = parts.scheme?.lowercased(), ["https","http"].contains(scheme),
              let host = parts.host, !host.isEmpty, !host.contains("%"),
              parts.user == nil, parts.password == nil,
              (1...65535).contains(parts.port ?? 443) else { return nil }
        if scheme == "http", parts.port == 80 { parts.port = nil }
        parts.scheme = "https"
        return parts.url
    }

    static func input(_ raw: String, engine: Engine?) -> URL? {
        let text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, !text.contains("\\"),
              text.rangeOfCharacter(from: .controlCharacters) == nil else { return nil }
        let lower = text.lowercased()
        let explicit = lower.hasPrefix("https://") || lower.hasPrefix("http://")
        let authority = String(text.prefix { !"/?#".contains($0) })
        let head = authority.lowercased()
        let hasPort = head.lastIndex(of: ":").map {
            let tail = head[head.index(after: $0)...]
            return !tail.isEmpty && tail.allSatisfy(\.isNumber)
        } ?? false
        let domain = head.contains(".") || head == "localhost" || head.hasPrefix("localhost:") || head.hasPrefix("[")
        if !explicit, !head.contains(" "), head.contains(":"), !(domain && (hasPort || head.hasPrefix("["))) {
            return nil
        }
        if explicit || (domain && !head.contains(" ")) {
            guard let url = URL(string: explicit ? text : "https://" + text),
                  let secure = web(url) else { return nil }
            return clean(secure)
        }
        guard !text.contains("://"), !text.hasPrefix("/"), !head.contains("@") else { return nil }
        return engine?.search(text)
    }
}
