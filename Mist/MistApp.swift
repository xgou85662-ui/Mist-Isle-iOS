import SwiftUI

@main
struct MistApp: App {
    var body: some Scene {
        WindowGroup { Start().preferredColorScheme(.dark).tint(.tide) }
    }
}

// A separate window also covers sheets, menus and the web page in the app switcher.
@MainActor
final class Curtain: ObservableObject {
    private var mask: UIWindow?
    func cover() {
        guard mask == nil, let scene = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }).first else { return }
        let window = UIWindow(windowScene: scene)
        window.windowLevel = .alert + 10
        window.rootViewController = UIHostingController(rootView: ZStack {
            Color.night.ignoresSafeArea()
            Image("Mark").resizable().frame(width: 88, height: 88).clipShape(.rect(cornerRadius: 22))
        })
        window.isHidden = false
        mask = window
    }
    func uncover() {
        mask?.isHidden = true
        mask = nil
    }
}

struct Start: View {
    @State private var session: Session?
    @State private var failed = false
    @State private var attempt = 0
    @StateObject private var curtain = Curtain()
    @Environment(\.scenePhase) private var phase

    var body: some View {
        ZStack {
            Color.night.ignoresSafeArea()
            if let session {
                Browser(store: session)
            } else {
                VStack(spacing: 18) {
                    Image("Mark").resizable().frame(width: 86, height: 86).clipShape(.rect(cornerRadius: 20))
                    if failed {
                        Text("防护规则未就绪，已暂停浏览")
                        Button("重试") { failed = false; attempt += 1 }
                    } else {
                        Text("正在准备隐私防护").font(.subheadline).foregroundStyle(.secondary)
                        ProgressView().tint(.tide)
                    }
                }
            }
        }
        .task(id: attempt) {
            guard session == nil else { return }
            do {
                let model = Session(try await Protection.prepare())
                session = model
                #if DEBUG
                await Smoke.run(model)
                #endif
            } catch {
                failed = true
                #if DEBUG
                Smoke.record("FAIL protection: \(error)")
                #endif
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.willResignActiveNotification)) { _ in
            curtain.cover()
        }
        .onChange(of: phase) { _, new in
            switch new {
            case .inactive: curtain.cover()
            case .background:
                curtain.cover()
                session?.background()
            case .active:
                session?.foreground()
                Task { @MainActor in
                    try? await Task.sleep(for: .milliseconds(250))
                    if phase == .active { curtain.uncover() }
                }
            @unknown default: break
            }
        }
    }
}
