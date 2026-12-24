import SwiftUI
import WebKit

struct PanelHeader: View {
    let title: String
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        HStack {
            Text(title).font(.system(size: 23, weight: .bold))
            Spacer()
            Button { dismiss() } label: {
                Image(systemName: "xmark").font(.system(size: 13, weight: .bold))
                    .foregroundStyle(Color.soft).frame(width: 32,height: 32)
                    .background(.white.opacity(0.08), in: Circle())
            }.accessibilityLabel("关闭")
        }.padding(.horizontal, 22).padding(.top, 26).padding(.bottom, 8)
    }
}

struct AddressPanel: View {
    @ObservedObject var store: Session
    let tab: Tab
    @State private var text = ""
    @State private var invalid = false
    @FocusState private var editing: Bool
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Menu {
                    Picker("搜索引擎", selection: $store.engine) {
                        ForEach(Engine.allCases) { engine in Text(engine.rawValue).tag(engine) }
                    }
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName:"magnifyingglass")
                        Text(store.engine.rawValue)
                        Image(systemName:"chevron.down").font(.caption.bold())
                    }.font(.subheadline.weight(.medium))
                }
                Spacer()
                Button("取消") { store.sheet = nil }.foregroundStyle(Color.soft)
            }
            HStack(spacing: 6) {
                TextField("搜索或输入网址", text: $text)
                    .keyboardType(.webSearch).textInputAutocapitalization(.never)
                    .autocorrectionDisabled().privacySensitive().focused($editing)
                    .submitLabel(.go).onSubmit { submit() }
                    .onChange(of: text) { _,_ in invalid = false }
                    .onReceive(NotificationCenter.default.publisher(for: UITextField.textDidBeginEditingNotification)) { note in
                        guard let field = note.object as? UITextField else { return }
                        DispatchQueue.main.async { field.selectAll(nil) }
                    }
                if !text.isEmpty {
                    Button { text = ""; editing = true } label: {
                        Image(systemName: "xmark.circle.fill").foregroundStyle(Color.soft).frame(width: 30, height: 38)
                    }.accessibilityLabel("清空")
                }
                Button { submit() } label: {
                    Image(systemName: "arrow.right").font(.headline.bold()).foregroundStyle(Color.night)
                        .frame(width: 36, height: 36).background(Color.tide, in: Circle())
                }.accessibilityLabel("前往")
            }.padding(.leading, 16).padding(.trailing, 9).frame(height: 56)
                .background(Color.panel, in: .rect(cornerRadius: 19))
                .overlay(RoundedRectangle(cornerRadius: 19).strokeBorder(Color.tide.opacity(0.45)))
            if invalid {
                Text("请检查输入。仅支持网页地址或搜索词。").font(.footnote).foregroundStyle(.orange)
            } else {
                Label("输入时不联网，提交后才会发送搜索词。", systemImage: "lock.fill")
                    .font(.footnote).foregroundStyle(Color.soft)
            }
            if let url = tab.address {
                HStack {
                    Button { store.copyLink() } label: { Label("复制链接", systemImage: "doc.on.doc") }
                    Spacer()
                    Button { store.newTab(url, keepStrict: tab.strict) } label: { Label("在新标签页打开", systemImage: "plus.square.on.square") }
                }.font(.subheadline).padding(.top, 6)
            }
            Spacer()
        }.padding(.horizontal, 20).padding(.top, 30)
            .onAppear { text = tab.address?.absoluteString ?? ""; editing = true }
    }
    private func submit() {
        guard let url = Address.input(text, engine: store.engine) else { invalid = true; return }
        store.sheet = nil
        tab.load(url)
    }
}

struct PrivacyPanel: View {
    @ObservedObject var store: Session
    @ObservedObject var tab: Tab
    var body: some View {
        VStack(spacing: 0) {
            PanelHeader(title: "隐私防护")
            ScrollView {
                VStack(spacing: 18) {
                    HStack(spacing: 14) {
                        Image("Mark").resizable().frame(width: 58, height: 58).clipShape(.rect(cornerRadius: 15))
                        VStack(alignment: .leading, spacing: 5) {
                            Text(tab.home ? "无痕标签页" : tab.host).font(.headline).lineLimit(1).truncationMode(.head)
                            Text(tab.filter ? "已启用 \(store.rules.count) 个域名的拦截规则" : "当前标签页已暂停广告拦截")
                                .font(.system(size: 13)).foregroundStyle(tab.filter ? Color.tide : .orange)
                        }
                        Spacer()
                    }
                    VStack(alignment: .leading, spacing: 16) {
                        Toggle(isOn: Binding(get: { tab.filter }, set: { tab.setFilter($0) })) {
                            Label("拦截广告与跟踪器", systemImage: "hand.raised")
                        }
                        Divider()
                        Toggle(isOn: Binding(get: { tab.strict }, set: { tab.setStrict($0) })) {
                            Label("严格模式", systemImage: "bolt.shield")
                        }
                        Text("限制第三方图片、字体等资源并停用网页 JavaScript。部分网站可能无法正常显示。")
                            .font(.footnote).foregroundStyle(Color.soft).fixedSize(horizontal: false, vertical: true)
                    }.padding(17).background(Color.panel, in: .rect(cornerRadius: 20))
                    Text("以上开关仅对当前标签页生效，改动会刷新页面。")
                        .font(.footnote).foregroundStyle(Color.soft).frame(maxWidth: .infinity, alignment: .leading)
                    VStack(spacing: 17) {
                        detail("lock","仅允许 HTTPS 网页")
                        detail("square.on.square","独立的临时网站数据")
                        detail("eye.slash","限制第三方 Cookie")
                        detail("link","清理常见链接跟踪参数")
                        detail("video.slash","拒绝网页摄像头与麦克风请求")
                    }.padding(17).background(Color.panel, in: .rect(cornerRadius: 20))
                    Text("雾屿不会隐藏你的 IP 地址，网站仍可能通过登录信息或设备特征识别你。")
                        .font(.footnote).foregroundStyle(Color.soft).frame(maxWidth: .infinity, alignment: .leading)
                }.padding(.horizontal, 20).padding(.vertical, 16)
            }
        }.presentationDetents([.large])
    }
    private func detail(_ icon: String, _ title: String) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon).frame(width: 20).foregroundStyle(Color.soft)
            Text(title).font(.subheadline)
            Spacer()
            Image(systemName: "checkmark").font(.caption.bold()).foregroundStyle(Color.tide)
        }
    }
}

struct MenuPanel: View {
    @ObservedObject var store: Session
    @ObservedObject var tab: Tab
    var body: some View {
        VStack(spacing: 10) {
            PanelHeader(title: tab.home ? "雾屿" : "网页选项")
            ScrollView {
                VStack(spacing: 6) {
                    row("plus.square","新建无痕标签页") { store.newTab() }
                    if !tab.home {
                        row("bookmark","收藏当前网页") { store.sheet = .add }
                        row("link","复制干净链接") { store.copyLink() }
                        HStack(spacing: 18) {
                            Image(systemName:"textformat.size").foregroundStyle(Color.tide).frame(width: 22)
                            Text("网页缩放")
                            Spacer()
                            Zoom(web: tab.web)
                        }.frame(height: 46).padding(.horizontal, 14)
                    }
                    row("book","收藏夹") { store.sheet = .favorites }
                    row("checkmark.shield","隐私防护") { store.sheet = .privacy }
                    row("gearshape","浏览器设置") { store.sheet = .settings }
                    if !tab.home {
                        row("xmark.square","关闭当前标签页") { store.sheet = nil; store.remove(tab) }
                    }
                }.padding(.horizontal, 10)
            }
        }.presentationDetents([.height(tab.home ? 335 : 550), .large])
    }

    private func row(_ symbol: String, _ title: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 18) {
                Image(systemName: symbol).frame(width: 22).foregroundStyle(Color.tide)
                Text(title).foregroundStyle(.white)
                Spacer()
                Image(systemName:"chevron.right").font(.caption.bold()).foregroundStyle(Color.soft)
            }.frame(height: 46).padding(.horizontal, 14).contentShape(Rectangle())
        }
    }
}

struct Zoom: View {
    let web: WKWebView?
    @State private var level = 100
    var body: some View {
        HStack(spacing: 12) {
            Button { change(-10) } label: { Image(systemName:"minus.circle") }.disabled(level <= 60)
            Button("\(level)%") { change(100 - level) }.font(.subheadline.monospacedDigit())
            Button { change(10) } label: { Image(systemName:"plus.circle") }.disabled(level >= 180)
        }.onAppear { level = Int(((web?.pageZoom ?? 1) * 100).rounded()) }
    }
    private func change(_ delta: Int) { level += delta; web?.pageZoom = CGFloat(level) / 100 }
}

struct SettingsPanel: View {
    @ObservedObject var store: Session
    var body: some View {
        VStack(spacing: 0) {
            PanelHeader(title:"浏览器设置")
            Form {
                Section {
                    Picker("默认搜索引擎", selection: $store.engine) {
                        ForEach(Engine.allCases) { Text($0.rawValue).tag($0) }
                    }
                    Toggle("新标签页启用严格模式", isOn: $store.defaultStrict)
                } footer: {
                    Text("严格模式关闭网页脚本，限制部分第三方资源。已有标签页保持各自的设置。")
                }.listRowBackground(Color.panel)
                Section {
                    Picker("切到后台后清理", selection: $store.delay) {
                        ForEach(EraseDelay.allCases) { Text($0.label).tag($0) }
                    }
                } header: { Text("会话") } footer: {
                    Text("默认立即关闭所有标签页并移除临时数据。延时到期后，若系统已暂停应用，下次回到前台时清理。手动保存的收藏和设置会保留。")
                }.listRowBackground(Color.panel)
                Section {
                    LabeledContent("本地过滤域名", value: "\(store.rules.count)")
                    LabeledContent("浏览器版本", value: "1.0.0")
                } header: { Text("关于雾屿") } footer: {
                    Text("规则来源为 Peter Lowe 的广告与跟踪服务器列表（pgl.yoyo.org/adservers）和雾屿补充规则，随版本更新。无广告 SDK，无浏览历史数据库。网页和搜索服务仍能看到你发送给它们的请求。")
                }.listRowBackground(Color.panel)
            }.scrollContentBackground(.hidden)
        }
    }
}
