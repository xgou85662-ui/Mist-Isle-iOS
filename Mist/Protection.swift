import Foundation
import CryptoKit
import WebKit

@MainActor
final class Protection {
    let base: WKContentRuleList
    let ads: WKContentRuleList
    let strict: WKContentRuleList
    let count: Int

    private init(_ base: WKContentRuleList, _ ads: WKContentRuleList, _ strict: WKContentRuleList, _ count: Int) {
        self.base = base
        self.ads = ads
        self.strict = strict
        self.count = count
    }

    static func prepare() async throws -> Protection {
        let data = try await Task.detached(priority: .userInitiated) { () throws -> (String, Int) in
            guard let url = Bundle.main.url(forResource: "PeterLowe", withExtension: "txt")
            else { throw CocoaError(.fileNoSuchFile) }
            let domains = DomainRules.domains(from: try String(contentsOf: url, encoding: .utf8))
            guard domains.count >= 3500 else { throw CocoaError(.fileReadCorruptFile) }
            return (try DomainRules.ads(domains), domains.count)
        }.value
        let base = try await compile(DomainRules.base())
        let ads = try await compile(data.0)
        let strict = try await compile(DomainRules.strict())
        return Protection(base, ads, strict, data.1)
    }

    private static func compile(_ json: String) async throws -> WKContentRuleList {
        let id = "mist-" + SHA256.hash(data: Data(json.utf8)).map { String(format: "%02x", $0) }.joined()
        guard let store = WKContentRuleListStore.default() else { throw CocoaError(.fileReadUnknown) }
        return try await withCheckedThrowingContinuation { continuation in
            store.lookUpContentRuleList(forIdentifier: id) { cached, _ in
                if let cached {
                    continuation.resume(returning: cached)
                    return
                }
                store.compileContentRuleList(forIdentifier: id, encodedContentRuleList: json) { list, error in
                    if let list { continuation.resume(returning: list) }
                    else { continuation.resume(throwing: error ?? CocoaError(.fileReadCorruptFile)) }
                }
            }
        }
    }
}
