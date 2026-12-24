import SwiftUI

struct TabList: View {
    @ObservedObject var store: Session
    @State private var confirm = false
    var body: some View {
        VStack(spacing: 0) {
            PanelHeader(title: "无痕标签页 · \(store.tabs.count)")
            ScrollView {
                VStack(spacing: 12) {
                    ForEach(store.tabs) { tab in
                        TabRow(tab: tab, store: store)
                    }
                }.padding(20)
            }
            HStack {
                Button("全部清理", role: .destructive) { confirm = true }
                Spacer()
                Button { store.newTab() } label: {
                    Label("新建标签页", systemImage: "plus").font(.subheadline.weight(.semibold))
                        .foregroundStyle(Color.night).padding(.horizontal, 16).padding(.vertical, 13)
                        .background(Color.tide, in: Capsule())
                }
            }.padding(20)
        }
        .confirmationDialog("清理所有临时数据并关闭标签页？", isPresented: $confirm, titleVisibility: .visible) {
            Button("全部清理", role: .destructive) { store.erase() }
            Button("取消", role: .cancel) {}
        }
    }
}

struct TabRow: View {
    @ObservedObject var tab: Tab
    @ObservedObject var store: Session
    var body: some View {
        HStack(spacing: 6) {
            Button { store.switchTo(tab) } label: {
                HStack(spacing: 14) {
                    Image(systemName: tab.home ? "house" : "globe").font(.title3)
                        .frame(width: 42,height: 42).background(.white.opacity(0.06), in: Circle())
                        .foregroundStyle(Color.tide)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(tab.label).lineLimit(1).font(.headline).foregroundStyle(.white)
                        Text(tab.home ? "雾屿" : tab.host).lineLimit(1).truncationMode(.head)
                            .font(.footnote).foregroundStyle(Color.soft)
                    }
                    Spacer()
                }.contentShape(Rectangle())
            }
            Button { store.remove(tab) } label: {
                Image(systemName:"xmark").font(.subheadline.weight(.semibold)).foregroundStyle(Color.soft)
                    .frame(width: 40,height: 44)
            }.accessibilityLabel("关闭标签页")
        }.padding(.leading, 14).padding(.trailing, 6).padding(.vertical, 14)
            .background(Color.panel, in: .rect(cornerRadius: 20))
            .overlay(RoundedRectangle(cornerRadius: 20).strokeBorder(store.active === tab ? Color.tide : .clear))
    }
}

struct Favorites: View {
    @ObservedObject var store: Session
    @State private var error = false
    @State private var edit: EditMode = .inactive
    var body: some View {
        VStack(spacing: 0) {
            PanelHeader(title: "收藏夹")
            HStack {
                Button { store.sheet = .add } label: { Label("添加网站", systemImage: "plus") }
                Spacer()
                Button(edit == .active ? "完成" : "管理") {
                    withAnimation { edit = edit == .active ? .inactive : .active }
                }.disabled(store.favorites.isEmpty && edit == .inactive)
            }.font(.subheadline).padding(.horizontal, 22).padding(.top, 12)
            List {
                Section {
                    ForEach(store.favorites) { item in
                        Button {
                            store.sheet = nil
                            store.active.load(item.url)
                        } label: {
                            HStack(spacing: 14) {
                                Tile(item: item).frame(width: 44, height: 44)
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(item.name).font(.headline).foregroundStyle(.white).lineLimit(1)
                                    Text(item.url.host() ?? "").font(.caption).foregroundStyle(Color.soft)
                                        .lineLimit(1).truncationMode(.head)
                                }
                                Spacer()
                            }.padding(.vertical, 4)
                        }
                    }.onDelete { offsets in
                        var updated = store.favorites
                        updated.remove(atOffsets: offsets)
                        error = !store.save(updated)
                    }.onMove { offsets, destination in
                        var updated = store.favorites
                        updated.move(fromOffsets: offsets, toOffset: destination)
                        error = !store.save(updated)
                    }
                } footer: { Text("前四项会显示在起始页。使用「管理」调整顺序或删除。收藏仅保存在这台设备上。") }
                    .listRowBackground(Color.panel)
            }.environment(\.editMode, $edit).scrollContentBackground(.hidden)
        }.alert("未能保存收藏夹", isPresented: $error) { Button("好") {} }
    }
}

struct AddFavorite: View {
    @ObservedObject var store: Session
    let current: URL?
    let label: String
    @State private var name = ""
    @State private var address = ""
    @State private var error = ""
    var body: some View {
        VStack(spacing: 0) {
            PanelHeader(title: "添加到常用网站")
            ScrollView {
                VStack(alignment:.leading,spacing:16) {
                    TextField("网站名称", text: $name)
                        .padding(16).background(Color.panel, in: .rect(cornerRadius: 16))
                    TextField("网站地址，例如 example.com", text: $address)
                        .textInputAutocapitalization(.never).autocorrectionDisabled().keyboardType(.URL)
                        .padding(16).background(Color.panel, in: .rect(cornerRadius: 16))
                    if !error.isEmpty { Text(error).foregroundStyle(.orange).font(.footnote) }
                    Text("将把名称和网址保存到本机收藏夹首位。若网址包含私密信息，请在保存前手动移除。")
                        .font(.footnote).foregroundStyle(Color.soft)
                    Button { submit() } label: {
                        Text("保存").fontWeight(.semibold).frame(maxWidth: .infinity).frame(height: 50)
                            .background(Color.tide, in: Capsule()).foregroundStyle(Color.night)
                    }
                }.padding(20)
            }
        }.onAppear {
            if let current {
                name = label.isEmpty ? (current.host() ?? "") : label
                address = Address.clean(current).absoluteString
            }
        }
    }
    private func submit() {
        guard let url = Address.input(address, engine:nil) else { error = "请输入有效的网站地址"; return }
        let title = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let item = Favorite(name: title.isEmpty ? (url.host() ?? "网站") : String(title.prefix(90)), url:url)
        if store.save([item] + store.favorites.filter({ $0.url != url })) {
            store.sheet = nil
            store.notify("已保存到收藏夹")
        } else { error = "保存失败，请稍后重试" }
    }
}
