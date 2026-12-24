import Foundation

enum DomainRules {
    static let additional = """
    hm.baidu.com hmma.baidu.com hmcdn.baidu.com cpro.baidu.com pos.baidu.com
    cb.baidu.com eclick.baidu.com mobads.baidu.com mobads-logs.baidu.com
    union.baidu.com tanx.com alimama.com atanx.alicdn.com
    adashx.m.taobao.com log.mmstat.com mmstat.com
    cnzz.com cnzz.net umeng.com umengcloud.com umengacs.com umeng.co
    tongji.qq.com pingtcss.qq.com beacon.qq.com gdt.qq.com l.qq.com mi.gdt.qq.com
    trace.qq.com report.qq.com ad.qq.com adsmind.gdtimg.com doubleclick.net
    adservice.google.com googlesyndication.com googleadservices.com googletagservices.com
    googletagmanager.com google-analytics.com analytics.google.com connect.facebook.net
    ads.twitter.com analytics.twitter.com bat.bing.com clarity.ms hotjar.com fullstory.com
    scorecardresearch.com criteo.net criteo.com taboola.com outbrain.com adsrvr.org
    ad.bilibili.com data.bilibili.com cm.bilibili.com ad.tencentmusic.com
    ad.xiaomi.com tracking.miui.com pangolin-sdk-toutiao.com
    log.byteoversea.com log.snssdk.com ad.toutiao.com ad.zijieapi.com
    zgsdk.zhugeio.com zhihu-web-analytics.zhihu.com adash.man.aliyuncs.com
    ad.weibo.com sax.sina.com.cn beacon.sina.com.cn ad.sina.com.cn
    analytics.tiktok.com ads.tiktok.com pixel.wp.com pixel.rubiconproject.com
    """

    static func domains(from source: String) -> [String] {
        var output = Set(additional.split(whereSeparator: \.isWhitespace).map(String.init))
        for line in source.split(whereSeparator: \.isNewline) where line.hasPrefix("127.0.0.1 ") {
            let value = String(line.dropFirst(10))
            if value.range(of: #"^[a-z0-9-]+(\.[a-z0-9-]+)+$"#, options: .regularExpression) != nil {
                output.insert(value)
            }
        }
        return output.sorted()
    }

    typealias Rule = [String: [String: Any]]
    static func serialize(_ rules: [Rule]) throws -> String {
        let data = try JSONSerialization.data(withJSONObject: rules, options: .sortedKeys)
        return String(decoding: data, as: UTF8.self)
    }
    static func ads(_ domains: [String]) throws -> String {
        var rules: [Rule] = domains.map { domain in
            let escaped = domain.replacingOccurrences(of: ".", with: "\\.")
            return ["trigger": ["url-filter": #"^[a-z]+://([^/:]+\.)?"# + escaped + "[/:]"],
                    "action": ["type":"block"]]
        }
        let selectors = [
            ".adsbygoogle", "ins.adsbygoogle", "iframe[id^='google_ads_iframe']",
            "[id^='div-gpt-ad']", "[data-ad-slot]", "[data-ad-client]", ".ad-container",
            ".ad-banner", ".ad-wrapper", ".adsbox", ".advertisement", ".sponsored-ad",
            "#ad_banner", "#ad-container", ".banner-ad", ".ad-slot", ".ad-placeholder",
            ".sponsor-ad", "[aria-label='广告']", "[aria-label='Advertisement']"
        ]
        rules.append(["trigger":["url-filter":".*"],
                      "action":["type":"css-display-none","selector":selectors.joined(separator: ", ")]])
        return try serialize(rules)
    }
    static func base() throws -> String {
        try serialize([
            ["trigger":["url-filter":"^http:"], "action":["type":"block"]],
            ["trigger":["url-filter":"^ws:"], "action":["type":"block"]],
            ["trigger":["url-filter":".*", "resource-type":["ping"]], "action":["type":"block"]],
            ["trigger":["url-filter":".*", "load-type":["third-party"]], "action":["type":"block-cookies"]]
        ])
    }
    static func strict() throws -> String {
        try serialize([["trigger":["url-filter":".*", "load-type":["third-party"],
                                  "resource-type":["script","image","style-sheet","font","raw","media","svg-document"]],
                        "action":["type":"block"]]])
    }
}
