import SwiftUI

struct TransactionsView: View {
    @EnvironmentObject var store: AppStore
    @State private var sheet: EditTarget<Tx>? = nil

    private var monthTitle: String {
        let f = DateFormatter()
        f.dateFormat = "MMMM yyyy"
        return f.string(from: store.curMonth)
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    HStack {
                        Button { store.curMonth = store.addMonths(store.curMonth, -1) } label: { Image(systemName: "chevron.left") }
                        Spacer()
                        Text(monthTitle).font(.system(size: 16, weight: .semibold))
                        Spacer()
                        Button { store.curMonth = store.addMonths(store.curMonth, 1) } label: { Image(systemName: "chevron.right") }
                    }
                    .buttonStyle(.borderless)
                }
                let txs = store.monthTxs()
                if txs.isEmpty {
                    Text("No transactions this month.").foregroundColor(T.muted)
                }
                ForEach(txs) { t in
                    TxRow(tx: t)
                        .contentShape(Rectangle())
                        .onTapGesture { sheet = EditTarget(item: t) }
                }
                .onDelete { offsets in
                    let list = txs
                    for o in offsets { store.deleteTx(list[o].id) }
                }
            }
            .navigationTitle("Transactions")
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button { sheet = EditTarget(item: nil) } label: { Image(systemName: "plus.circle.fill") }
                }
            }
            .sheet(item: $sheet) { target in
                TxEditor(existing: target.item)
            }
        }
    }
}

struct TxRow: View {
    @EnvironmentObject var store: AppStore
    var tx: Tx

    var body: some View {
        let withdraw = tx.kind == "Income" && tx.amount < 0
        let plus = (tx.kind == "Income" && tx.amount >= 0) || (tx.kind == "Saving" && tx.amount < 0)
        var clr = T.danger
        if withdraw { clr = T.danger }
        else if tx.kind == "Income" { clr = store.accent.mixed(with: RGB(r: 0, g: 0, b: 0), 0.18).color }
        else if tx.kind == "Saving" { clr = T.info }
        let f = DateFormatter()
        f.dateFormat = "dd MMM yyyy"
        return HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(tx.category).font(.system(size: 16, weight: .medium)).foregroundColor(T.ink)
                Text(f.string(from: tx.date) + "  -  " + (withdraw ? "Withdraw" : tx.kind))
                    .font(.system(size: 12)).foregroundColor(clr)
            }
            Spacer()
            Text((plus ? "+ " : "- ") + money(abs(tx.amount)))
                .font(.system(size: 16, weight: .bold)).foregroundColor(clr)
        }
    }
}

struct TxEditor: View {
    @EnvironmentObject var store: AppStore
    @Environment(\.dismiss) private var dismiss
    var existing: Tx?

    @State private var kind = "Expense"
    @State private var date = Date()
    @State private var category = "Food"
    @State private var amount = ""
    @State private var error = ""
    @State private var askDelete = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("Type", selection: $kind) {
                        Text("Income").tag("Income")
                        Text("Expense").tag("Expense")
                        Text("Saving").tag("Saving")
                    }
                    .pickerStyle(.segmented)
                    DatePicker("Date", selection: $date, displayedComponents: .date)
                    TextField("Category", text: $category)
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack {
                            ForEach(Cats.list(for: kind), id: \.self) { c in
                                Button(c) { category = c }
                                    .buttonStyle(.bordered)
                                    .controlSize(.small)
                            }
                        }
                    }
                    TextField("Amount", text: $amount).keyboardType(.decimalPad)
                }
                if !error.isEmpty {
                    Section { Text(error).foregroundColor(T.danger) }
                }
                if existing != nil {
                    Section {
                        Button("Delete transaction", role: .destructive) { askDelete = true }
                    }
                }
            }
            .navigationTitle(existing == nil ? "New transaction" : "Edit transaction")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button(existing == nil ? "Save" : "Update") { save() } }
            }
            .confirmationDialog("Delete the selected transaction?", isPresented: $askDelete, titleVisibility: .visible) {
                Button("Delete", role: .destructive) {
                    if let e = existing { store.deleteTx(e.id) }
                    dismiss()
                }
            }
            .onChange(of: kind) { k in
                if !Cats.list(for: k).contains(category) { category = Cats.list(for: k)[0] }
            }
            .onAppear {
                if let e = existing {
                    kind = e.kind
                    date = e.date
                    category = e.category
                    amount = inputText(abs(e.amount))
                }
            }
        }
    }

    private func save() {
        guard let a = parseAmount(amount), a > 0 else { error = "Enter an amount greater than 0."; return }
        let c = category.trimmingCharacters(in: .whitespaces)
        if c.isEmpty { error = "Choose or type a category."; return }
        if let e = existing {
            if let err = store.updateTx(e.id, date: date, kind: kind, category: c, amount: a) { error = err; return }
        } else {
            store.addTx(date: date, kind: kind, category: c, amount: a)
        }
        store.curMonth = store.monthStart(date)
        dismiss()
    }
}
