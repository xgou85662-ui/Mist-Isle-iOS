import Foundation

var total = 0
func check(_ value: Bool, _ name: String) {
    precondition(value, "Failed: \(name)")
    total += 1
}
func address(_ text: String) -> String? { Address.input(text, engine: .duck)?.absoluteString }
check(address(" http://example.org:80/a ") == "https://example.org/a", "upgrade")
check(address("EXAMPLE.org:8443")?.lowercased() == "https://example.org:8443", "port")
check(address("https://example.org/test?utm_source=x&v=1&fbclid=2#read") == "https://example.org/test?v=1#read", "clean")
check(address("example.org?%75tm_campaign=hello&UTM_source=1") == "https://example.org", "keys")
check(address("https://example.org/x?foo=%2F%3D&foo=2+3&flag&spm=1#sec") == "https://example.org/x?foo=%2F%3D&foo=2+3&flag#sec", "encoded")
let signed = "https://example.org/?utm_a=1&X-Amz-Signature=xyz"
check(address(signed) == signed, "signature")
for bad in ["about:blank","javascript:alert(1)","file:///a","data:text/html,x","mailto:user@example.org","tel:100","https://a@example.org","ftp://test.com","http://","http://test.org:70000","/abc", "user@example.com", ""] {
    check(address(bad) == nil, "scheme or credentials \(bad)")
}
for engine in Engine.allCases {
    let url = Address.input("雾屿 C++ & #", engine: engine)!
    let parts = URLComponents(url: url, resolvingAgainstBaseURL: false)!
    check(parts.queryItems?.first?.value == "雾屿 C++ & #" && !url.absoluteString.contains("+"), "search")
}
check(Address.input("plain keywords", engine: nil) == nil, "bookmarks never search")
let domains = DomainRules.domains(from: try String(contentsOfFile: "Mist/PeterLowe.txt", encoding: .utf8))
check(domains.count >= 3580 && domains.contains("hm.baidu.com") && domains.contains("doubleclick.net"), "source")
let data = try DomainRules.ads(domains)
let list = try JSONSerialization.jsonObject(with: Data(data.utf8)) as! [DomainRules.Rule]
let pattern = list[domains.firstIndex(of:"doubleclick.net")!]["trigger"]!["url-filter"] as! String
for name in ["https://a.b.doubleclick.net/s","https://doubleclick.net:443/path"] {
    check(name.range(of: pattern, options: .regularExpression) != nil, "match")
}
for name in ["https://notdoubleclick.net/s","https://doubleclick.net.example.com/","https://site.org/?doubleclick.net/"] {
    check(name.range(of: pattern, options: .regularExpression) == nil, "boundary")
}
print("PASS \(total) offline checks. \(domains.count) unique domains.")
