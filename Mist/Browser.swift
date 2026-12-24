import SwiftUI
import WebKit

extension Color {
    static let tide = Color(red: 0.44, green: 0.94, blue: 0.83)
    static let night = Color(red: 0.021, green: 0.062, blue: 0.109)
    static let panel = Color(red: 0.06, green: 0.114, blue: 0.17)
    static let soft = Color(red: 0.67, green: 0.76, blue: 0.84)
}

struct Browser: View {
    @ObservedObject var store: Session
    var body: some View {
        Page(store: store, tab: store.active)
            .id(store.active.id)
            .overlay(alignment: .top) {
                if let toast = store.toast {
                    Text(toast).font(.subheadline.weight(.medium))
                        .padding(.horizontal, 18).padding(.vertical, 12)
                        .background(.regularMaterial, in: Capsule()).padding(.top, 10)
                        .transition(.move(edge: .top).combined(with: .opacity))
                        .allowsHitTesting(false)
                }
            }
            .animation(.easeOut(duration: 0.23), value: store.toast)
            .sheet(item: $store.sheet) { which in
                Group {
                    switch which {
                    case .address: AddressPanel(store: store, tab: store.active)
                    case .tabs: TabList(store: store)
                    case .privacy: PrivacyPanel(store: store, tab: store.active)
                    case .settings: SettingsPanel(store: store)
                    case .menu: MenuPanel(store: store, tab: store.active)
                    case .favorites: Favorites(store: store)
                    case .add: AddFavorite(store: store, current: store.active.address, label: store.active.title)
                    }
                }.tint(.tide).preferredColorScheme(.dark)
                    .presentationBackground(Color.night)
                    .presentationCornerRadius(28)
                    .presentationDragIndicator(.visible)
            }
            .confirmationDialog("清除这次浏览？", isPresented: $store.confirmErase, titleVisibility: .visible) {
                Button("关闭所有标签页并清理", role: .destructive) { store.erase() }
                Button("取消", role: .cancel) {}
            } message: { Text("将移除临时 Cookie、缓存和登录状态。手动保存的收藏和设置会保留。") }
    }
}

struct Page: View {
    @ObservedObject var store: Session
    @ObservedObject var tab: Tab
    @Environment(\.verticalSizeClass) var vertical
    var body: some View {
        VStack(spacing: 0) {
            if let web = tab.web {
                ZStack {
                    WebSurface(web: web)
                    if let error = tab.failure {
                        Color.night
                        VStack(spacing: 16) {
                            Image(systemName: "shield.slash").font(.largeTitle).foregroundStyle(Color.tide)
                            Text("无法打开页面").font(.title2.bold())
                            Text(tab.host).lineLimit(2)
                            Text(error).font(.callout).foregroundStyle(Color.soft).multilineTextAlignment(.center)
                            HStack {
                                Button("关闭标签页") { store.remove(tab) }.buttonStyle(.bordered)
                                Button("重试") { tab.refresh() }.buttonStyle(.borderedProminent).foregroundStyle(Color.night)
                            }
                        }.padding(24)
                    }
                }.frame(maxWidth: .infinity, maxHeight: .infinity)
                if tab.loading { ProgressView(value: tab.progress).tint(.tide).frame(height: 2) }
                urlBar
            } else {
                Home(store: store, tab: tab)
            }
            if tab.home || vertical != .compact { dock }
        }
        .background {
            if tab.home {
                GeometryReader { proxy in
                    ZStack {
                        Image("Lagoon").resizable().scaledToFill()
                            .frame(width: proxy.size.width, height: proxy.size.height).clipped()
                        LinearGradient(stops: [.init(color: .clear, location: 0.38),
                                                .init(color: Color.night.opacity(0.22), location: 0.51),
                                                .init(color: Color.night.opacity(0.60), location: 0.70),
                                                .init(color: Color.night.opacity(0.38), location: 1.0)],
                                       startPoint: .top, endPoint: .bottom)
                    }
                }.ignoresSafeArea()
            } else { Color.night.ignoresSafeArea() }
        }
        .buttonStyle(.plain)
    }

    private var urlBar: some View {
        HStack(spacing: 0) {
            if vertical == .compact {
                icon("chevron.left","后退") { goBack() }
                icon("chevron.right","前进") { tab.web?.goForward() }.disabled(!tab.canForward)
            }
            HStack(spacing: 0) {
                icon(tab.filter ? "checkmark.shield.fill" : "shield.slash", "隐私防护") {
                    store.sheet = .privacy
                }.foregroundStyle(tab.filter ? Color.tide : .orange)
                Button { store.sheet = .address } label: {
                    HStack(spacing: 5) {
                        if tab.strict { Image(systemName:"bolt.shield.fill").foregroundStyle(Color.tide) }
                        Text(tab.host).lineLimit(1).truncationMode(.head).font(.system(size: 15, weight: .medium))
                    }.frame(maxWidth: .infinity, minHeight: 42).contentShape(Rectangle())
                }
                icon(tab.loading ? "xmark" : "arrow.clockwise", tab.loading ? "停止" : "刷新") {
                    if tab.loading { tab.web?.stopLoading() } else { tab.refresh() }
                }
            }
            .background(.white.opacity(0.09), in: Capsule())
            if vertical == .compact {
                tabButton
                icon("ellipsis","更多") { store.sheet = .menu }
            }
        }.padding(.horizontal, 14).padding(.top, 6).padding(.bottom, 3)
    }

    private func goBack() {
        if tab.canBack || (tab.failure != nil && tab.web?.url != nil) { tab.back() }
        else { store.remove(tab) }
    }

    private var dock: some View {
        HStack {
            if tab.home {
                icon("bookmark","收藏夹") { store.sheet = .favorites }
                Spacer()
                icon("plus","新建无痕标签页") { store.newTab(); store.sheet = .address }
            } else {
                icon("chevron.left", tab.canBack ? "后退" : "关闭标签页并返回") { goBack() }
                Spacer()
                icon("chevron.right","前进") { tab.web?.goForward() }.opacity(tab.canForward ? 1 : 0.32).disabled(!tab.canForward)
            }
            Spacer()
            Button { store.confirmErase = true } label: {
                Image(systemName: "flame.fill").font(.system(size: 22, weight: .medium))
                    .foregroundStyle(Color.tide).frame(width: 50, height: 46)
                    .background(Color.tide.opacity(0.12), in: Capsule())
                    .overlay(Capsule().strokeBorder(Color.tide.opacity(0.16)))
            }.accessibilityLabel("清理全部浏览数据")
            Spacer()
            tabButton
            Spacer()
            icon("ellipsis", "更多") { store.sheet = .menu }
        }
        .foregroundStyle(Color.white.opacity(0.94))
        .padding(.horizontal, 18).padding(.vertical, tab.home ? 9 : 4)
        .background {
            if tab.home {
                Capsule().fill(Color.white.opacity(0.065))
                    .overlay(Capsule().strokeBorder(Color.white.opacity(0.11)))
            }
        }
        .padding(.horizontal, tab.home ? 19 : 4).padding(.bottom, tab.home ? 11 : 2)
    }
    private var tabButton: some View {
        Button { store.sheet = .tabs } label: {
            Text(store.tabs.count > 99 ? "99+" : "\(store.tabs.count)")
                .font(.system(size: 12, weight: .bold, design: .rounded))
                .frame(width: 22, height: 22).overlay(RoundedRectangle(cornerRadius: 6).stroke(lineWidth: 1.8))
                .frame(width: 44, height: 44).contentShape(Rectangle())
        }.accessibilityLabel("\(store.tabs.count) 个标签页")
    }

    private func icon(_ name: String, _ title: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: name).font(.system(size: 20, weight: .medium))
                .frame(width: 44, height: 44).contentShape(Rectangle())
        }.accessibilityLabel(title)
    }
}

struct Home: View {
    @ObservedObject var store: Session
    @ObservedObject var tab: Tab
    var body: some View {
        GeometryReader { geo in
            let wide = geo.size.width > geo.size.height
            let small = geo.size.height < 565
            VStack(spacing: 0) {
                HStack(spacing: 10) {
                    Image("Mark").resizable().frame(width: 40, height: 40).clipShape(.rect(cornerRadius: 12))
                    Text("雾屿").font(.system(size: 24, weight: .semibold)).tracking(2)
                    Spacer()
                    Button { store.sheet = .privacy } label: {
                        HStack(spacing: 6) {
                            Image(systemName: tab.filter ? "checkmark.shield.fill" : "shield.slash")
                            Text(!tab.filter ? "拦截已关" : (tab.strict ? "严格防护" : "防护中"))
                            Image(systemName: "chevron.right").font(.system(size: 10, weight: .semibold))
                        }.font(.system(size: 13, weight: .medium))
                            .foregroundStyle(tab.filter ? Color.tide : .orange)
                            .padding(.horizontal, 13).frame(height: 36)
                            .background(Color.tide.opacity(0.09), in: Capsule())
                            .overlay(Capsule().strokeBorder(Color.tide.opacity(0.21)))
                    }
                }.frame(height: 46)
                Spacer(minLength: 4)
                Button { store.sheet = .address } label: {
                    HStack(spacing: 13) {
                        Image(systemName: "magnifyingglass").font(.system(size: 20, weight: .medium))
                            .foregroundStyle(.white)
                        Text("搜索或输入网址").font(.system(size: 17, weight: .regular)).foregroundStyle(.white.opacity(0.83))
                        Spacer()
                        Image(systemName: "arrow.up.right")
                            .font(.system(size: 17, weight: .bold))
                            .frame(width: 40, height: 40).background(Color.tide, in: Circle()).foregroundStyle(Color.night)
                    }
                    .padding(.leading, 22).padding(.trailing, 10).frame(height: small ? 56 : 62)
                    .background(Color(red: 0.06, green: 0.15, blue: 0.22).opacity(0.74), in: Capsule())
                    .background(.ultraThinMaterial, in: Capsule())
                    .overlay(Capsule().strokeBorder(.white.opacity(0.24)))
                    .shadow(color: .black.opacity(0.16), radius: 20, y: 8)
                }.accessibilityLabel("搜索或输入网址")
                if !wide || geo.size.height > 250 {
                    HStack {
                        Text("常用网站").font(.system(size: 15, weight: .semibold))
                        Spacer()
                        Button { store.sheet = .favorites } label: {
                            HStack(spacing: 4) {
                                Text("全部").font(.system(size: 13))
                                Image(systemName: "chevron.right").font(.system(size: 10, weight: .medium))
                            }.foregroundStyle(Color.soft).frame(height: 40)
                        }
                    }.padding(.top, small ? 8 : 22)
                    HStack(alignment: .top, spacing: 0) {
                        ForEach(store.favorites.prefix(4)) { item in
                            Button { tab.load(item.url) } label: { Shortcut(item: item, small: small) }
                        }
                        Button { store.sheet = .add } label: { Shortcut(item: nil, small: small) }
                        if store.favorites.count < 4 {
                            ForEach(store.favorites.count..<4, id: \.self) { _ in
                                Color.clear.frame(maxWidth: .infinity).frame(height: 1)
                            }
                        }
                    }.padding(.horizontal, -7).padding(.top, 5)
                }
                Color.clear.frame(height: wide ? 4 : max(18, geo.size.height * (small ? 0.095 : 0.135)))
            }.padding(.top, wide ? 1 : 14).padding(.horizontal, 24)
        }
    }
}

struct Shortcut: View {
    let item: Favorite?
    var small: Bool = false
    var body: some View {
        VStack(spacing: 9) {
            Tile(item: item).frame(width: small ? 44 : 50, height: small ? 44 : 50)
            Text(item?.name ?? "添加").font(.system(size: 12, weight: .medium))
                .foregroundStyle(.white.opacity(0.88)).lineLimit(1).truncationMode(.tail)
        }.frame(maxWidth: .infinity)
    }
}

struct Tile: View {
    let item: Favorite?
    var body: some View {
        let host = item?.url.host() ?? ""
        ZStack {
            RoundedRectangle(cornerRadius: 15, style: .continuous).fill(.white.opacity(0.09))
            RoundedRectangle(cornerRadius: 15, style: .continuous).strokeBorder(.white.opacity(0.14))
            if item == nil {
                Image(systemName:"plus").font(.system(size: 20, weight: .medium)).foregroundStyle(Color.soft)
            } else if host == "zh.wikipedia.org" {
                Text("W").font(.custom("Georgia", size: 27)).foregroundStyle(.white)
            } else if host == "github.com" {
                Image(systemName:"chevron.left.forwardslash.chevron.right").font(.system(size: 19, weight: .bold)).foregroundStyle(Color.tide)
            } else if host == "www.bilibili.com" {
                Image(systemName:"tv").font(.system(size: 22, weight: .semibold)).foregroundStyle(Color(red:1,green:0.56,blue:0.72))
            } else if host == "www.zhihu.com" {
                Text("知").font(.system(size: 24,weight:.semibold)).foregroundStyle(Color(red:0.38,green:0.70,blue:1))
            } else {
                Text(String(item?.name.prefix(1) ?? "")).font(.title3.bold()).foregroundStyle(Color.tide)
            }
        }
    }
}
