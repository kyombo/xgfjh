import SwiftUI

@main
struct MoneyTrackApp: App {
    @StateObject private var store = AppStore()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(store)
                .preferredColorScheme(.light)
                .onOpenURL { url in store.handleURL(url) }
        }
    }
}

struct RootView: View {
    @EnvironmentObject var store: AppStore

    var body: some View {
        if store.user == nil {
            LampLoginView()
        } else {
            MainTabs()
        }
    }
}
