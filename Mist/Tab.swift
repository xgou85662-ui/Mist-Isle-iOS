import WebKit
import SwiftUI

@MainActor
final class Tab: NSObject, ObservableObject, Identifiable, WKNavigationDelegate, WKUIDelegate {
    let id = UUID()
    let rules: Protection
    @Published private(set) var web: WKWebView?
    @Published private(set) var url: URL?
    @Published private(set) var title = ""
    @Published private(set) var loading = false
    @Published private(set) var progress: Double = 0
    @Published private(set) var canBack = false
    @Published private(set) var canForward = false
    @Published private(set) var filter = true
    @Published private(set) var strict = false
    @Published var failure: String?
    var notify: ((String) -> Void)?
    var openTab: ((URL) -> Void)?
    private var observations: [NSKeyValueObservation] = []
    private var requested: URL?
    private var closed = false

    init(_ rules: Protection) { self.rules = rules }
    var address: URL? { failure == nil ? (url ?? requested) : (requested ?? url) }
    var host: String { address?.host() ?? "雾屿" }
    var home: Bool { web == nil }
    var label: String { home ? "起始页" : (title.isEmpty || failure != nil ? host : title) }

    private func createView() -> WKWebView {
        let config = WKWebViewConfiguration()
        config.websiteDataStore = .nonPersistent()
        config.preferences.javaScriptCanOpenWindowsAutomatically = false
        config.preferences.isFraudulentWebsiteWarningEnabled = true
        config.allowsInlineMediaPlayback = true
        config.allowsAirPlayForMediaPlayback = false
        config.allowsPictureInPictureMediaPlayback = false
        config.mediaTypesRequiringUserActionForPlayback = .all
        let controller = config.userContentController
        controller.add(rules.base)
        if filter { controller.add(rules.ads) }
        if strict { controller.add(rules.strict) }
        // Privacy preference signal. No native message bridge or remote scripts.
        let source = """
        try { Object.defineProperty(navigator,'globalPrivacyControl',{value:true}); } catch (_) {}
        """
        controller.addUserScript(WKUserScript(source: source, injectionTime: .atDocumentStart, forMainFrameOnly: false))
        let view = WKWebView(frame: .zero, configuration: config)
        view.navigationDelegate = self
        view.uiDelegate = self
        view.allowsLinkPreview = false
        view.allowsBackForwardNavigationGestures = true
        view.isInspectable = false
        view.scrollView.contentInsetAdjustmentBehavior = .never
        web = view
        observations = [
            watch(view, \.url), watch(view, \.title), watch(view, \.isLoading),
            watch(view, \.estimatedProgress), watch(view, \.canGoBack), watch(view, \.canGoForward)
        ]
        return view
    }

    private func watch<T>(_ view: WKWebView, _ path: KeyPath<WKWebView, T>) -> NSKeyValueObservation {
        view.observe(path, options: [.new]) { [weak self] view, _ in
            DispatchQueue.main.async { [weak self, weak view] in
                guard let self, let view, view === self.web else { return }
                self.url = view.url
                self.title = view.title ?? ""
                self.loading = view.isLoading
                self.progress = view.estimatedProgress
                self.canBack = view.canGoBack
                self.canForward = view.canGoForward
            }
        }
    }

    func setFilter(_ enabled: Bool) {
        guard enabled != filter else { return }
        filter = enabled
        let controller = web?.configuration.userContentController
        if enabled { controller?.add(rules.ads) } else { controller?.remove(rules.ads) }
        refresh()
    }

    func setStrict(_ enabled: Bool) {
        guard enabled != strict else { return }
        strict = enabled
        let controller = web?.configuration.userContentController
        if enabled { controller?.add(rules.strict) } else { controller?.remove(rules.strict) }
        refresh()
    }

    func load(_ target: URL) {
        guard !closed, let secure = Address.web(target) else { return }
        let dest = Address.clean(secure)
        requested = dest
        failure = nil
        let view = web ?? createView()
        view.load(URLRequest(url: dest, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 35))
    }

    func refresh() {
        if failure != nil || web?.url == nil {
            if let requested { load(requested) }
        } else {
            web?.reload()
        }
    }

    func back() {
        if failure != nil, web?.url != nil { failure = nil; requested = web?.url }
        else if canBack { web?.goBack() }
    }

    func close() {
        closed = true
        notify = nil
        openTab = nil
        observations.removeAll()
        guard let view = web else { return }
        view.navigationDelegate = nil
        view.uiDelegate = nil
        view.stopLoading()
        view.pauseAllMediaPlayback()
        view.configuration.userContentController.removeAllUserScripts()
        let data = view.configuration.websiteDataStore
        data.removeData(ofTypes: WKWebsiteDataStore.allWebsiteDataTypes(), modifiedSince: .distantPast) {}
        web = nil
        requested = nil
        title = ""
        url = nil
        failure = nil
    }

    func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction,
                 preferences: WKWebpagePreferences, decisionHandler: @escaping (WKNavigationActionPolicy, WKWebpagePreferences) -> Void) {
        if action.targetFrame?.isMainFrame == true { preferences.allowsContentJavaScript = !strict }
        guard !closed, let raw = action.request.url else {
            decisionHandler(.cancel, preferences)
            return
        }
        let isMain = action.targetFrame?.isMainFrame == true
        let newWindow = action.targetFrame == nil
        if strict && !isMain && !newWindow {
            decisionHandler(.cancel, preferences)
            return
        }
        if !isMain && !newWindow && ["about","blob","data"].contains(raw.scheme?.lowercased() ?? "") {
            decisionHandler(.allow, preferences)
            return
        }
        guard let safe = Address.web(raw) else {
            decisionHandler(.cancel, preferences)
            if action.navigationType == .linkActivated { notify?("已阻止非网页链接") }
            return
        }
        let get = action.request.httpMethod == "GET"
        if newWindow {
            decisionHandler(.cancel, preferences)
            if action.navigationType == .linkActivated && get { openTab?(safe) }
            else { notify?("已阻止弹窗") }
            return
        }
        if raw.scheme?.lowercased() != "https" {
            decisionHandler(.cancel, preferences)
            if isMain && get && action.navigationType == .linkActivated { load(safe) }
            else if isMain { notify?("已阻止不安全的连接") }
            return
        }
        if isMain && get && action.navigationType == .linkActivated && Address.clean(safe) != safe {
            decisionHandler(.cancel, preferences)
            load(safe)
            return
        }
        if isMain { requested = raw; failure = nil }
        decisionHandler(.allow, preferences)
    }

    func webView(_ webView: WKWebView, decidePolicyFor response: WKNavigationResponse,
                 decisionHandler: @escaping (WKNavigationResponsePolicy) -> Void) {
        guard !closed, response.canShowMIMEType,
              let url = response.response.url, url.scheme == "https", Address.web(url) != nil else {
            decisionHandler(.cancel)
            if response.isForMainFrame { notify?("已阻止下载或不支持的内容") }
            return
        }
        decisionHandler(.allow)
    }

    func webView(_ webView: WKWebView, requestMediaCapturePermissionFor origin: WKSecurityOrigin,
                 initiatedByFrame frame: WKFrameInfo, type: WKMediaCaptureType,
                 decisionHandler: @escaping (WKPermissionDecision) -> Void) {
        decisionHandler(.deny)
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        showError(error)
    }
    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        showError(error)
    }
    private func showError(_ error: Error) {
        let value = error as NSError
        if closed || value.code == NSURLErrorCancelled || (value.domain == "WebKitErrorDomain" && value.code == 102) { return }
        if value.code == NSURLErrorNotConnectedToInternet { failure = "设备当前没有连接到网络。" }
        else if (-1206 ... -1200).contains(value.code) { failure = "无法验证此网站的安全连接。雾屿已停止访问。" }
        else { failure = "请检查网址和网络连接，或确认网站支持 HTTPS。" }
    }
    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        failure = "网页进程已结束，可重新加载页面。"
    }
}

struct WebSurface: UIViewRepresentable {
    let web: WKWebView
    func makeUIView(context: Context) -> WKWebView { web }
    func updateUIView(_ view: WKWebView, context: Context) {}
}

#if DEBUG
extension Tab {
    func testView() -> WKWebView { web ?? createView() }
}
#endif
