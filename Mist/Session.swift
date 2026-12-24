import SwiftUI
import WebKit

struct Favorite: Codable, Identifiable {
    var id = UUID()
    var name: String
    var url: URL
    static var starters: [Favorite] {
        [("维基百科","https://zh.wikipedia.org/"), ("GitHub","https://github.com/"),
         ("哔哩哔哩","https://www.bilibili.com/"), ("知乎","https://www.zhihu.com/")].map {
            Favorite(name: $0.0, url: URL(string: $0.1)!)
        }
    }
}

enum EraseDelay: Int, CaseIterable, Identifiable {
    case immediately = 0, minute = 60, five = 300, manual = -1
    var id: Int { rawValue }
    var label: String {
        switch self {
        case .immediately: return "立即"
        case .minute: return "1 分钟后"
        case .five: return "5 分钟后"
        case .manual: return "仅手动清理"
        }
    }
}

enum Sheet: String, Identifiable {
    case address, privacy, tabs, menu, settings, favorites, add
    var id: String { rawValue }
}

@MainActor
final class Session: ObservableObject {
    let rules: Protection
    @Published var active: Tab
    @Published private(set) var tabs: [Tab]
    @Published var sheet: Sheet?
    @Published var toast: String?
    @Published var confirmErase = false
    @Published private(set) var favorites: [Favorite] = []
    @Published var engine: Engine {
        didSet { UserDefaults.standard.set(engine.rawValue, forKey: "engine") }
    }
    @Published var delay: EraseDelay {
        didSet { UserDefaults.standard.set(delay.rawValue, forKey: "delay") }
    }
    @Published var defaultStrict: Bool {
        didSet { UserDefaults.standard.set(defaultStrict, forKey: "strict") }
    }
    private let path = URL.applicationSupportDirectory.appending(path: "Isle", directoryHint: .isDirectory)
    private var file: URL { path.appending(path: "Favorites.json") }
    private var message: Task<Void, Never>?
    private var departed: ContinuousClock.Instant?
    private var expiry: Task<Void, Never>?

    init(_ rules: Protection) {
        self.rules = rules
        let defaults = UserDefaults.standard
        engine = Engine(rawValue: defaults.string(forKey: "engine") ?? "") ?? .duck
        delay = EraseDelay(rawValue: defaults.integer(forKey: "delay")) ?? .immediately
        defaultStrict = defaults.bool(forKey: "strict")
        let initial = Tab(rules)
        tabs = [initial]
        active = initial
        connect(initial)
        if FileManager.default.fileExists(atPath: file.path) {
            do { favorites = try JSONDecoder().decode([Favorite].self, from: Data(contentsOf: file)) }
            catch { notify("暂时无法读取收藏夹") }
        } else { favorites = Favorite.starters }
    }

    private func connect(_ tab: Tab) {
        tab.setStrict(defaultStrict)
        tab.openTab = { [weak self, weak tab] url in
            guard let self, self.active === tab else { return }
            self.newTab(url, keepStrict: tab?.strict ?? false)
        }
        tab.notify = { [weak self, weak tab] text in
            guard let self, self.active === tab else { return }
            self.notify(text)
        }
    }

    func notify(_ value: String) {
        message?.cancel()
        toast = value
        message = Task {
            try? await Task.sleep(for: .seconds(2))
            if !Task.isCancelled { toast = nil }
        }
    }

    func newTab(_ url: URL? = nil, keepStrict: Bool = false) {
        sheet = nil
        let created = Tab(rules)
        connect(created)
        if keepStrict { created.setStrict(true) }
        tabs.append(created)
        switchTo(created)
        if let url { created.load(url) }
    }

    func switchTo(_ tab: Tab) {
        sheet = nil
        guard tab !== active else { return }
        active.web?.pauseAllMediaPlayback()
        active = tab
    }

    func remove(_ tab: Tab) {
        guard let index = tabs.firstIndex(where: { $0 === tab }) else { return }
        if tabs.count == 1 { erase(); return }
        tabs.remove(at: index)
        if active === tab { active = tabs[min(index, tabs.count - 1)] }
        tab.close()
    }

    func erase(silent: Bool = false) {
        sheet = nil
        confirmErase = false
        let old = tabs
        let fresh = Tab(rules)
        connect(fresh)
        tabs = [fresh]
        active = fresh
        old.forEach { $0.close() }
        toast = nil
        if !silent { notify("所有标签页与临时数据已清理") }
    }

    func background() {
        active.web?.pauseAllMediaPlayback()
        departed = .now
        expiry?.cancel()
        if delay == .immediately {
            erase(silent: true)
            departed = nil
        } else if delay != .manual {
            let seconds = delay.rawValue
            expiry = Task { [weak self] in
                try? await Task.sleep(for: .seconds(seconds))
                if Task.isCancelled { return }
                self?.foreground()
            }
        }
    }

    func foreground() {
        expiry?.cancel()
        if let departed, delay != .manual, departed.duration(to: .now) >= .seconds(delay.rawValue) {
            erase(silent: true)
        }
        departed = nil
    }

    @discardableResult
    func save(_ items: [Favorite]) -> Bool {
        do {
            var directory = path
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true,
                attributes: [.protectionKey: FileProtectionType.complete])
            var flags = URLResourceValues()
            flags.isExcludedFromBackup = true
            try directory.setResourceValues(flags)
            try JSONEncoder().encode(items).write(to: file, options: [.atomic, .completeFileProtection])
            favorites = items
            return true
        } catch { return false }
    }

    func copyLink() {
        guard let url = active.address else { return }
        UIPasteboard.general.setItems([["public.utf8-plain-text": Address.clean(url).absoluteString]],
                                     options: [.localOnly: true, .expirationDate: Date().addingTimeInterval(60)])
        sheet = nil
        notify("已复制链接，剪贴板保留 1 分钟")
    }
}
