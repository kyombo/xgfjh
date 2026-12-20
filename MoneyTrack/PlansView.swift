import SwiftUI

struct PlansView: View {
    @EnvironmentObject var store: AppStore
    @State private var sheet: EditTarget<Plan>? = nil
    @State private var buying: Plan? = nil

    private func stillText(_ n: Int, _ need: Double) -> String {
        let word = n == 1 ? "item" : "items"
        return "Still to buy: \(n) \(word)  -  total \(money(need))"
    }

    private func balanceText(_ bal: Double, _ need: Double, _ none: Bool) -> String {
        var s = "Available balance: \(money(bal))"
        if !none {
            if bal >= need { s += "  -  enough for everything" } else { s += "  -  short by \(money(need - bal))" }
        }
        return s
    }

    private var buyTitle: String {
        let n = buying?.name ?? ""
        let c = money(buying?.cost ?? 0)
        return "Buy \"\(n)\" for \(c)?"
    }

    var body: some View {
        let bal = store.balance
        let open = store.data.plans.filter { !$0.bought }
        let need = open.reduce(0.0) { $0 + $1.cost }
        return ScrollView {
            VStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    if open.isEmpty {
                        Text("Nothing left to buy. Tap + to add what you plan to buy.").font(.system(size: 14)).foregroundColor(T.ink)
                    } else {
                        Text(stillText(open.count, need))
                            .font(.system(size: 14, weight: .semibold)).foregroundColor(T.ink)
                    }
                    Text(balanceText(bal, need, open.isEmpty))
                        .font(.system(size: 13)).foregroundColor(T.muted)
                }
                .card()

                ForEach(store.plansSorted()) { p in
                    let pct: Double = p.bought ? 100 : (p.cost > 0 && bal > 0 ? min(100.0, bal / p.cost * 100.0) : 0)
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text(p.name).font(.system(size: 17, weight: .bold)).foregroundColor(T.ink).lineLimit(1)
                            Spacer()
                            Text(p.bought ? "Bought" : String(format: "%.0f%%", pct))
                                .font(.system(size: 15, weight: .bold)).foregroundColor(p.bought ? T.muted : T.info)
                        }
                        Text(money(p.cost)).font(.system(size: 14)).foregroundColor(T.muted)
                        SlimBar(value: pct, color: pct >= 100 ? store.accent.color : T.info)
                        if !p.bought && pct >= 100 {
                            PrimaryButton(title: "Buy", color: store.accent.color) { buying = p }
                        }
                    }
                    .card()
                    .opacity(p.bought ? 0.6 : 1)
                    .onTapGesture { sheet = EditTarget(item: p) }
                }
            }
            .padding(14)
        }
        .background(T.bg)
        .navigationTitle("Plans")
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Button { sheet = EditTarget(item: nil) } label: { Image(systemName: "plus.circle.fill") }
            }
        }
        .sheet(item: $sheet) { t in PlanEditor(existing: t.item) }
        .confirmationDialog(buyTitle,
                            isPresented: Binding(get: { buying != nil }, set: { if !$0 { buying = nil } }),
                            titleVisibility: .visible) {
            Button("Buy - record as expense today") {
                if let b = buying { store.buyPlan(b.id, recordExpense: true) }
                buying = nil
            }
            Button("Cancel", role: .cancel) { buying = nil }
        }
    }
}

struct PlanEditor: View {
    @EnvironmentObject var store: AppStore
    @Environment(\.dismiss) private var dismiss
    var existing: Plan?

    @State private var name = ""
    @State private var cost = ""
    @State private var error = ""
    @State private var askDelete = false
    @State private var askBought = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Item you plan to buy", text: $name)
                    TextField("Cost", text: $cost).keyboardType(.decimalPad)
                }
                if !error.isEmpty { Section { Text(error).foregroundColor(T.danger) } }
                if let e = existing {
                    Section {
                        if !e.bought { Button("Mark as bought") { askBought = true } }
                        Button("Delete plan", role: .destructive) { askDelete = true }
                    }
                }
            }
            .navigationTitle(existing == nil ? "New plan" : "Edit plan")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button(existing == nil ? "Save" : "Update") { save() } }
            }
            .confirmationDialog("Delete the selected plan?", isPresented: $askDelete, titleVisibility: .visible) {
                Button("Delete", role: .destructive) {
                    if let e = existing { store.deletePlan(e.id) }
                    dismiss()
                }
            }
            .confirmationDialog("Mark as bought?", isPresented: $askBought, titleVisibility: .visible) {
                Button("Yes - also record the cost as an expense today") {
                    if let e = existing { store.buyPlan(e.id, recordExpense: true) }
                    dismiss()
                }
                Button("No - only mark it as bought") {
                    if let e = existing { store.buyPlan(e.id, recordExpense: false) }
                    dismiss()
                }
                Button("Cancel", role: .cancel) {}
            }
            .onAppear {
                if let e = existing { name = e.name; cost = inputText(e.cost) }
            }
        }
    }

    private func save() {
        let n = name.trimmingCharacters(in: .whitespaces)
        if n.isEmpty { error = "Enter the item you plan to buy."; return }
        guard let c = parseAmount(cost), c > 0 else { error = "Enter a cost greater than 0."; return }
        if let e = existing { store.updatePlan(e.id, name: n, cost: c) } else { store.addPlan(name: n, cost: c) }
        dismiss()
    }
}
