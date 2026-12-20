import SwiftUI

struct SavingsView: View {
    @EnvironmentObject var store: AppStore
    @State private var amount = ""
    @State private var date = Date()
    @State private var message: String? = nil
    @State private var title = "MoneyTrack"

    var body: some View {
        NavigationStack {
            List {
                Section("Savings (recorded as income - goals fill from this)") {
                    TextField("Amount", text: $amount).keyboardType(.decimalPad)
                    DatePicker("Date", selection: $date, displayedComponents: .date)
                    HStack(spacing: 12) {
                        PrimaryButton(title: "Deposit", color: store.accent.color) { deposit() }
                        PrimaryButton(title: "Withdraw", color: T.danger) { withdraw() }
                    }
                    .buttonStyle(.borderless)
                    HStack {
                        Text("In savings now").foregroundColor(T.muted)
                        Spacer()
                        Text(money(store.savingsTotal)).font(.system(size: 16, weight: .bold))
                    }
                }
                Section("History") {
                    let h = store.savingsHistory()
                    if h.isEmpty { Text("No savings yet.").foregroundColor(T.muted) }
                    ForEach(h) { t in
                        HStack {
                            VStack(alignment: .leading) {
                                Text(t.amount >= 0 ? "Deposit" : "Withdraw").font(.system(size: 15, weight: .semibold))
                                    .foregroundColor(t.amount >= 0 ? store.accent.color : T.danger)
                                Text(dmy(t.date)).font(.system(size: 12)).foregroundColor(T.muted)
                            }
                            Spacer()
                            Text((t.amount >= 0 ? "+ " : "- ") + money(abs(t.amount)))
                                .font(.system(size: 15, weight: .bold))
                                .foregroundColor(t.amount >= 0 ? store.accent.color : T.danger)
                        }
                    }
                    .onDelete { offsets in
                        let h2 = h
                        for o in offsets { store.deleteTx(h2[o].id) }
                    }
                }
            }
            .navigationTitle("Savings")
            .alert(title, isPresented: Binding(get: { message != nil }, set: { if !$0 { message = nil } })) {
                Button("OK", role: .cancel) { message = nil }
            } message: {
                Text(message ?? "")
            }
        }
    }

    private func amountOk() -> Double? {
        guard let a = parseAmount(amount), a > 0 else {
            title = "MoneyTrack"
            message = "Enter an amount greater than 0."
            return nil
        }
        return a
    }

    private func deposit() {
        guard let a = amountOk() else { return }
        let reached = store.deposit(a, date: date)
        amount = ""
        if !reached.isEmpty {
            title = "Congratulations"
            message = reached.map { "Goal reached: " + $0 + "!" }.joined(separator: "\n")
        }
    }

    private func withdraw() {
        guard let a = amountOk() else { return }
        if let err = store.withdraw(a, date: date) {
            title = "MoneyTrack"
            message = err
            return
        }
        amount = ""
    }
}
