import SwiftUI

struct MainTabs: View {
    @EnvironmentObject var store: AppStore
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        TabView {
            DashboardView().tabItem { Label("Dashboard", systemImage: "house.fill") }
            TransactionsView().tabItem { Label("Transactions", systemImage: "list.bullet.rectangle") }
            SavingsView().tabItem { Label("Savings", systemImage: "banknote") }
            GoalsView().tabItem { Label("Goals", systemImage: "target") }
            MoreView().tabItem { Label("More", systemImage: "ellipsis.circle") }
        }
        .tint(store.accent.color)
        .task {
            while !Task.isCancelled {
                await store.botTick()
                try? await Task.sleep(nanoseconds: 30_000_000_000)
            }
        }
        .onChange(of: scenePhase) { phase in
            if phase == .active { Task { await store.botTick() } }
        }
        .onChange(of: store.data.txs.count) { _ in
            Task { await store.botTick() }
        }
        .alert("SMS import", isPresented: Binding(get: { store.smsNotice != nil }, set: { if !$0 { store.smsNotice = nil } })) {
            Button("OK", role: .cancel) { store.smsNotice = nil }
        } message: {
            Text(store.smsNotice ?? "")
        }
    }
}

struct MoreView: View {
    @EnvironmentObject var store: AppStore
    @AppStorage("currency") private var currency = "UGX"

    var body: some View {
        NavigationStack {
            List {
                Section {
                    NavigationLink { PlansView() } label: { Label("Plans", systemImage: "cart") }
                    NavigationLink { LoansView() } label: { Label("Loans", systemImage: "creditcard") }
                    NavigationLink { DailyView() } label: { Label("Daily expenses", systemImage: "checklist") }
                    NavigationLink { BotView() } label: { Label("Telegram bot", systemImage: "paperplane") }
                    NavigationLink { SmsView() } label: { Label("Phone SMS", systemImage: "message") }
                }
                Section("Account") {
                    HStack {
                        Text("Signed in as")
                        Spacer()
                        Text(store.user ?? "").foregroundColor(T.muted)
                    }
                    HStack {
                        Text("Currency symbol")
                        Spacer()
                        TextField("UGX", text: $currency)
                            .multilineTextAlignment(.trailing)
                            .frame(width: 80)
                            .textInputAutocapitalization(.characters)
                    }
                    Button("Sign out", role: .destructive) { store.signOut() }
                }
                Section {
                    Text("Your data is stored privately on this iPhone. Nothing is uploaded unless you turn on the Telegram bot or add a Claude API key.")
                        .font(.footnote).foregroundColor(T.muted)
                }
            }
            .navigationTitle("More")
        }
    }
}
