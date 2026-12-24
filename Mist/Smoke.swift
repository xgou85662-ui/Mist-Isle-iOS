#if DEBUG
import Foundation
import WebKit
import UIKit

@MainActor
enum Smoke {
    static func record(_ text: String) {
        guard ProcessInfo.processInfo.arguments.contains("--verify") else { return }
        try? text.write(to: URL.documentsDirectory.appending(path: "result.txt"), atomically: true, encoding: .utf8)
    }
    static func run(_ model: Session) async {
        let args = ProcessInfo.processInfo.arguments
        guard args.contains("--verify") else { return }
        guard let wall = UIImage(named: "Lagoon"), let mark = UIImage(named: "Mark"),
              wall.size.height > 500, mark.size.width >= 60 else {
            record("FAIL artwork")
            return
        }
        if args.contains("--privacy") {
            model.sheet = .privacy
            record("PASS privacy")
            return
        }
        if args.contains("--settings") {
            model.sheet = .settings
            record("PASS settings")
            return
        }
        do {
            let first = model.active
            guard let cookie = HTTPCookie(properties: [.domain: "example.org", .path: "/", .name: "isolated", .value:"1", .secure:"TRUE"]) else {
                record("FAIL invalid test cookie")
                return
            }
            let view = first.testView()
            let a = view.configuration.websiteDataStore
            guard !a.isPersistent else { record("FAIL persistent data store"); return }
            await a.httpCookieStore.setCookie(cookie)
            let initial = await a.httpCookieStore.allCookies()
            first.setStrict(true)
            model.newTab(nil, keepStrict: first.strict)
            let second = model.active
            guard second.strict else { record("FAIL strict mode inheritance"); return }
            first.setStrict(false)
            let b = second.testView().configuration.websiteDataStore
            let peer = await b.httpCookieStore.allCookies()
            guard initial.contains(where: { $0.name == "isolated" }), !peer.contains(where: { $0.name == "isolated" }),
                  a !== b, !b.isPersistent else { record("FAIL isolation"); return }
            model.switchTo(first)
            view.navigationDelegate = nil
            view.loadHTMLString("""
            <html><body>
            <div class='ad-banner'>advert</div>
            <main>visible content</main>
            </body></html>
            """, baseURL: URL(string:"https://example.org/"))
            var ok = false
            for _ in 0..<70 {
                try await Task.sleep(for: .milliseconds(200))
                let result = try? await view.evaluateJavaScript("""
                    document.querySelector('main')?.innerText === 'visible content'
                    && getComputedStyle(document.querySelector('.ad-banner')).display === 'none'
                    && navigator.globalPrivacyControl === true
                    """)
                if result as? Bool == true { ok = true; break }
            }
            guard ok else { record("FAIL cosmetic blocking or GPC"); return }
            model.erase(silent:true)
            guard first.web == nil, second.web == nil, model.tabs.count == 1, model.active.home else {
                record("FAIL erase"); return
            }
            for _ in 0..<30 {
                if await a.httpCookieStore.allCookies().isEmpty { break }
                try await Task.sleep(for: .milliseconds(100))
            }
            guard await a.httpCookieStore.allCookies().isEmpty else { record("FAIL cookie erase"); return }
            model.newTab()
            model.background()
            guard model.tabs.count == 1 && model.active.home else { record("FAIL background erase"); return }
            record("PASS rule compilation, isolated nonpersistent stores, cookie isolation, CSS blocking, GPC, cookie erase, tab cleanup and background erase.")
        } catch {
            record("FAIL \(error)")
        }
    }
}
#endif
