import SwiftUI

@main
struct MyWikiApp: App {
    @State private var store = WikiStore()
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(store)
        }
        .onChange(of: scenePhase) { _, phase in
            // 공유 확장에서 담아온 내용이 있으면 앱이 열릴 때 자동 정리
            if phase == .active {
                store.startNetworkMonitor()
                store.reload()
                Task { await store.processInbox() }
            }
        }
    }
}
