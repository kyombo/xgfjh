import SwiftUI

struct LoansView: View {
    @EnvironmentObject var store: AppStore
    @State private var sheet: EditTarget<Loan>? = nil
    @State private var paying: Loan? = nil

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                if store.data.loans.isEmpty {
                    Text("No loans. Tap + to register money you must pay back.").foregroundColor(T.muted).padding(.top, 40)
                }
                ForEach(store.loansSorted()) { l in
                    let left = max(0, l.total - l.paid)
                    let pct = l.total > 0 ? min(100.0, l.paid / l.total * 100.0) : 0
                    let done = left <= 0
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text(l.lender).font(.system(size: 17, weight: .bold)).foregroundColor(T.ink).lineLimit(1)
                            Spacer()
                            Text(String(format: "%.0f%%", pct)).font(.system(size: 17, weight: .bold)).foregroundColor(done ? store.accent.color : T.info)
                        }
                        Text("Paid " + money(l.paid) + " of " + money(l.total)).font(.system(size: 14)).foregroundColor(T.muted)
                        SlimBar(value: pct, color: done ? store.accent.color : T.info)
                        Text(done ? "Fully paid" : "Balance left: " + money(left) + dueText(l))
                            .font(.system(size: 13, weight: .semibold)).foregroundColor(T.ink)
                        if !done {
                            PrimaryButton(title: "Record payment", color: store.accent.color) { paying = l }
                        }
                    }
                    .card()
                    .onTapGesture { sheet = EditTarget(item: l) }
                }
            }
            .padding(14)
        }
        .background(T.bg)
        .navigationTitle("Loans")
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Button { sheet = EditTarget(item: nil) } label: { Image(systemName: "plus.circle.fill") }
            }
        }
        .sheet(item: $sheet) { t in LoanEditor(existing: t.item) }
        .sheet(item: $paying) { l in LoanPaySheet(loan: l) }
    }

    private func dueText(_ l: Loan) -> String {
        guard let d = l.dueDate else { return "" }
        let days = store.daysFromToday(d)
        let f = DateFormatter()
        f.dateFormat = "dd MMM yyyy"
        return "   -   due " + f.string(from: d) + (days >= 0 ? " (\(days) days)" : " (overdue)")
    }
}

struct LoanEditor: View {
    @EnvironmentObject var store: AppStore
    @Environment(\.dismiss) private var dismiss
    var existing: Loan?

    @State private var lender = ""
    @State private var total = ""
    @State private var hasDue = false
    @State private var due = Date()
    @State private var error = ""
    @State private var askDelete = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Lender (who you owe)", text: $lender)
                    TextField("Loan amount", text: $total).keyboardType(.decimalPad)
                    Toggle("Due date", isOn: $hasDue)
                    if hasDue { DatePicker("Due", selection: $due, displayedComponents: .date) }
                }
                if !error.isEmpty { Section { Text(error).foregroundColor(T.danger) } }
                if existing != nil {
                    Section {
                        Button("Delete loan", role: .destructive) { askDelete = true }
                        Text("Payments already recorded stay in your transaction history.").font(.footnote).foregroundColor(T.muted)
                    }
                }
            }
            .navigationTitle(existing == nil ? "New loan" : "Edit loan")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button(existing == nil ? "Save" : "Update") { save() } }
            }
            .confirmationDialog("Delete this loan?", isPresented: $askDelete, titleVisibility: .visible) {
                Button("Delete", role: .destructive) {
                    if let e = existing { store.deleteLoan(e.id) }
                    dismiss()
                }
            }
            .onAppear {
                if let e = existing {
                    lender = e.lender
                    total = inputText(e.total)
                    if let d = e.dueDate { hasDue = true; due = d }
                }
            }
        }
    }

    private func save() {
        let n = lender.trimmingCharacters(in: .whitespaces)
        if n.isEmpty { error = "Enter who the loan is from."; return }
        guard let t = parseAmount(total), t > 0 else { error = "Enter an amount greater than 0."; return }
        let dl: Date? = hasDue ? due : nil
        if let e = existing {
            if let err = store.updateLoan(e.id, lender: n, total: t, due: dl) { error = err; return }
        } else {
            store.addLoan(lender: n, total: t, due: dl)
        }
        dismiss()
    }
}

struct LoanPaySheet: View {
    @EnvironmentObject var store: AppStore
    @Environment(\.dismiss) private var dismiss
    var loan: Loan

    @State private var amount = ""
    @State private var error = ""
    @State private var confirmOver: Double? = nil
    @State private var finished = false

    private var remaining: Double { max(0, loan.total - loan.paid) }

    var body: some View {
        NavigationStack {
            Form {
                Section("Amount you are paying to \(loan.lender) (balance \(money(remaining)))") {
                    TextField("Amount", text: $amount).keyboardType(.decimalPad)
                }
                if !error.isEmpty { Section { Text(error).foregroundColor(T.danger) } }
            }
            .navigationTitle("Loan payment")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("Pay") { tryPay() } }
            }
            .confirmationDialog("This is more than your available balance. Continue anyway?",
                                isPresented: Binding(get: { confirmOver != nil }, set: { if !$0 { confirmOver = nil } }),
                                titleVisibility: .visible) {
                Button("Continue") {
                    if let a = confirmOver { doPay(a) }
                    confirmOver = nil
                }
                Button("Cancel", role: .cancel) { confirmOver = nil }
            }
            .alert("Congratulations", isPresented: $finished) {
                Button("OK") { dismiss() }
            } message: {
                Text("Loan fully paid: " + loan.lender + "!")
            }
            .onAppear { amount = inputText(remaining) }
        }
    }

    private func tryPay() {
        guard let a = parseAmount(amount), a > 0 else { error = "Enter a valid amount greater than 0."; return }
        if a > store.balance { confirmOver = a } else { doPay(a) }
    }

    private func doPay(_ a: Double) {
        let full = store.payLoan(loan.id, amount: a)
        store.curMonth = store.monthStart(Date())
        if full { finished = true } else { dismiss() }
    }
}
