import Foundation
import SwiftUI

@MainActor
final class AppStore: ObservableObject {
    @Published var accounts: [Account] = []
    @Published var user: String? = nil
    @Published var data = UserData() { didSet { saveData() } }
    @Published var accent: RGB = Lamp.palette[0]
    @Published var curMonth: Date = Date()
    @Published var botLog: String = ""
    @Published var smsNotice: String? = nil
    var pendingSms: String? = nil
    var botBusy = false

    let cal = Calendar.current

    init() {
        loadAccounts()
        if let s = UserDefaults.standard.string(forKey: "accent") {
            let p = s.split(separator: ",").compactMap { Double($0) }
            if p.count == 3 { accent = RGB(r: p[0], g: p[1], b: p[2]) }
        }
        curMonth = monthStart(Date())
    }

    // MARK: dates
    func day(_ d: Date) -> Date { cal.startOfDay(for: d) }
    var today: Date { day(Date()) }
    var tomorrow: Date { cal.date(byAdding: .day, value: 1, to: today) ?? today }
    func monthStart(_ d: Date) -> Date {
        let c = cal.dateComponents([.year, .month], from: d)
        return cal.date(from: c) ?? d
    }
    func addMonths(_ d: Date, _ n: Int) -> Date { cal.date(byAdding: .month, value: n, to: d) ?? d }
    func daysFromToday(_ d: Date) -> Int {
        return cal.dateComponents([.day], from: today, to: day(d)).day ?? 0
    }

    // MARK: files
    private var docs: URL { FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0] }
    private var accountsURL: URL { docs.appendingPathComponent("accounts.json") }
    private func dataURL(_ u: String) -> URL {
        let hex = u.lowercased().utf8.map { String(format: "%02x", $0) }.joined()
        return docs.appendingPathComponent("data_" + hex + ".json")
    }

    private func loadAccounts() {
        if let d = try? Data(contentsOf: accountsURL), let a = try? JSONDecoder().decode([Account].self, from: d) {
            accounts = a
        }
    }
    private func saveAccounts() {
        if let d = try? JSONEncoder().encode(accounts) { try? d.write(to: accountsURL, options: .atomic) }
    }
    private func saveData() {
        guard let u = user else { return }
        if let d = try? JSONEncoder().encode(data) { try? d.write(to: dataURL(u), options: .atomic) }
    }

    // MARK: accounts
    func setAccent(_ c: RGB) {
        accent = c
        UserDefaults.standard.set("\(c.r),\(c.g),\(c.b)", forKey: "accent")
    }

    func createAccount(_ username: String, _ password: String) -> String? {
        let u = username.trimmingCharacters(in: .whitespaces)
        if u.count < 3 { return "Username must be at least 3 characters." }
        if password.count < 6 { return "Password must be at least 6 characters." }
        if accounts.contains(where: { $0.username.lowercased() == u.lowercased() }) { return "That username is already taken." }
        accounts.append(Auth.make(username: u, password: password))
        saveAccounts()
        return signIn(u, password)
    }

    func signIn(_ username: String, _ password: String) -> String? {
        let u = username.trimmingCharacters(in: .whitespaces)
        guard let a = accounts.first(where: { $0.username.lowercased() == u.lowercased() }), Auth.verify(a, password: password) else {
            return "Wrong username or password."
        }
        if let d = try? Data(contentsOf: dataURL(a.username)), let ud = try? JSONDecoder().decode(UserData.self, from: d) {
            data = ud
        } else {
            data = UserData()
        }
        user = a.username
        curMonth = monthStart(Date())
        if let p = pendingSms {
            pendingSms = nil
            runSmsImport(p)
        }
        return nil
    }

    func signOut() {
        user = nil
        data = UserData()
    }

    // MARK: ids
    private func newId() -> Int {
        let i = data.nextId
        data.nextId = i + 1
        return i
    }

    // MARK: totals (same rules as the Windows app)
    func totals(from: Date = Date.distantPast, to: Date = Date.distantFuture) -> (inc: Double, expense: Double, saving: Double) {
        var inc = 0.0, ex = 0.0, sv = 0.0
        for t in data.txs where t.date >= from && t.date < to {
            if t.kind == "Income" { inc += t.amount }
            else if t.kind == "Expense" { ex += t.amount }
            else if t.kind == "Saving" { sv += t.amount }
        }
        return (inc, ex, sv)
    }

    var balance: Double {
        let a = totals()
        return a.inc - a.expense - a.saving
    }

    /// money in (deposits + other income) and money out (expenses + savings withdrawals) in [d1, d2)
    func inOut(_ d1: Date, _ d2: Date) -> (inc: Double, out: Double) {
        var inc = 0.0, out = 0.0
        for t in data.txs where t.date >= d1 && t.date < d2 {
            if t.kind == "Income" {
                if t.amount > 0 { inc += t.amount } else { out += -t.amount }
            } else if t.kind == "Expense" {
                out += t.amount
            }
        }
        return (inc, out)
    }

    func todayInOut() -> (inc: Double, out: Double) { inOut(today, tomorrow) }

    func todayCategories() -> [CatTotal] {
        var map: [String: Double] = [:]
        for t in data.txs where t.date >= today && t.date < tomorrow {
            if t.kind == "Expense" { map[t.category, default: 0] += t.amount }
            else if t.kind == "Income" && t.amount < 0 { map["Withdraw", default: 0] += -t.amount }
        }
        var out: [CatTotal] = []
        for (k, v) in map where v > 0 { out.append(CatTotal(name: k, total: v)) }
        out.sort { $0.total > $1.total }
        return out
    }

    func monthlySeries() -> [MonthPoint] {
        var out: [MonthPoint] = []
        let f = DateFormatter()
        f.dateFormat = "MMM"
        for i in 0..<6 {
            let s = addMonths(curMonth, i - 5)
            let e = addMonths(s, 1)
            let t = totals(from: s, to: e)
            out.append(MonthPoint(id: i, label: f.string(from: s), income: t.inc, expense: t.expense))
        }
        return out
    }

    func monthTxs() -> [Tx] {
        let s = curMonth
        let e = addMonths(s, 1)
        return data.txs.filter { $0.date >= s && $0.date < e }.sorted {
            if $0.date != $1.date { return $0.date > $1.date }
            return $0.id > $1.id
        }
    }

    var savingsTotal: Double {
        var s = 0.0
        for t in data.txs where t.kind == "Income" && t.category == "Savings" { s += t.amount }
        return s
    }

    // MARK: transactions
    @discardableResult
    func addTx(date: Date, kind: String, category: String, amount: Double, goalId: Int? = nil, loanId: Int? = nil, dailyId: Int? = nil) -> Int {
        let id = newId()
        data.txs.append(Tx(id: id, date: day(date), kind: kind, category: category, amount: amount, goalId: goalId, loanId: loanId, dailyId: dailyId))
        return id
    }

    func updateTx(_ id: Int, date: Date, kind: String, category: String, amount: Double) -> String? {
        guard let i = data.txs.firstIndex(where: { $0.id == id }) else { return nil }
        if data.txs[i].goalId != nil || data.txs[i].loanId != nil {
            return "This entry was made from Savings goals or Loans, so it can't be edited here. You can delete it instead."
        }
        data.txs[i].date = day(date)
        data.txs[i].kind = kind
        data.txs[i].category = category
        data.txs[i].amount = amount
        return nil
    }

    func deleteTx(_ id: Int) {
        guard let i = data.txs.firstIndex(where: { $0.id == id }) else { return }
        let t = data.txs[i]
        if let lid = t.loanId, let li = data.loans.firstIndex(where: { $0.id == lid }) {
            data.loans[li].paid = max(data.loans[li].paid - t.amount, 0)
        }
        data.txs.removeAll { $0.id == id }
    }

    // MARK: goals (progress comes from total income)
    func addGoal(name: String, target: Double, deadline: Date?, daily: Double?) {
        data.goals.append(Goal(id: newId(), name: name, target: target, deadline: deadline.map { day($0) }, daily: daily))
    }
    func updateGoal(_ id: Int, name: String, target: Double, deadline: Date?, daily: Double?) {
        guard let i = data.goals.firstIndex(where: { $0.id == id }) else { return }
        data.goals[i].name = name
        data.goals[i].target = target
        data.goals[i].deadline = deadline.map { day($0) }
        data.goals[i].daily = daily
    }
    func deleteGoal(_ id: Int) { data.goals.removeAll { $0.id == id } }

    // MARK: savings (savings ARE income, category "Savings")
    /// returns the names of goals reached by this deposit
    func deposit(_ amount: Double, date: Date) -> [String] {
        let before = totals().inc
        addTx(date: date, kind: "Income", category: "Savings", amount: amount)
        return data.goals.filter { $0.target > before && $0.target <= before + amount }.map { $0.name }
    }

    func withdraw(_ amount: Double, date: Date) -> String? {
        let saved = savingsTotal
        if amount > saved { return "You only have " + money(saved) + " in savings." }
        addTx(date: date, kind: "Income", category: "Savings", amount: -amount)
        return nil
    }

    func savingsHistory() -> [Tx] {
        let h = data.txs.filter { $0.kind == "Income" && $0.category == "Savings" }.sorted {
            if $0.date != $1.date { return $0.date > $1.date }
            return $0.id > $1.id
        }
        return Array(h.prefix(200))
    }

    // MARK: plans (progress = available balance vs cost)
    func addPlan(name: String, cost: Double) { data.plans.append(Plan(id: newId(), name: name, cost: cost)) }
    func updatePlan(_ id: Int, name: String, cost: Double) {
        guard let i = data.plans.firstIndex(where: { $0.id == id }) else { return }
        data.plans[i].name = name
        data.plans[i].cost = cost
    }
    func deletePlan(_ id: Int) { data.plans.removeAll { $0.id == id } }

    func buyPlan(_ id: Int, recordExpense: Bool) {
        guard let i = data.plans.firstIndex(where: { $0.id == id }), !data.plans[i].bought else { return }
        data.plans[i].bought = true
        if recordExpense {
            addTx(date: Date(), kind: "Expense", category: data.plans[i].name, amount: data.plans[i].cost)
            curMonth = monthStart(Date())
        }
    }

    func plansSorted() -> [Plan] {
        return data.plans.sorted {
            if $0.bought != $1.bought { return !$0.bought }
            return $0.id < $1.id
        }
    }

    // MARK: loans
    func addLoan(lender: String, total: Double, due: Date?) {
        data.loans.append(Loan(id: newId(), lender: lender, total: total, paid: 0, dueDate: due.map { day($0) }))
    }
    func updateLoan(_ id: Int, lender: String, total: Double, due: Date?) -> String? {
        guard let i = data.loans.firstIndex(where: { $0.id == id }) else { return nil }
        if total < data.loans[i].paid {
            return "The amount can't be less than what you have already paid (" + money(data.loans[i].paid) + ")."
        }
        data.loans[i].lender = lender
        data.loans[i].total = total
        data.loans[i].dueDate = due.map { day($0) }
        return nil
    }
    func deleteLoan(_ id: Int) { data.loans.removeAll { $0.id == id } }

    /// returns true when the loan is now fully paid
    func payLoan(_ id: Int, amount: Double) -> Bool {
        guard let i = data.loans.firstIndex(where: { $0.id == id }) else { return false }
        let remaining = data.loans[i].total - data.loans[i].paid
        var cat = "Loan - " + data.loans[i].lender
        if cat.count > 100 { cat = String(cat.prefix(100)) }
        addTx(date: Date(), kind: "Expense", category: cat, amount: amount, loanId: id)
        data.loans[i].paid += amount
        return amount >= remaining
    }

    func loansSorted() -> [Loan] {
        return data.loans.sorted {
            let a = ($0.total - $0.paid) <= 0
            let b = ($1.total - $1.paid) <= 0
            if a != b { return !a }
            return $0.id < $1.id
        }
    }

    // MARK: daily expenses (tick = expense on that date, untick removes it)
    func addDaily(name: String, amount: Double) { data.dailyItems.append(DailyItem(id: newId(), name: name, amount: amount)) }
    func updateDaily(_ id: Int, name: String, amount: Double) {
        guard let i = data.dailyItems.firstIndex(where: { $0.id == id }) else { return }
        data.dailyItems[i].name = name
        data.dailyItems[i].amount = amount
    }
    func deleteDaily(_ id: Int) {
        for i in 0..<data.txs.count where data.txs[i].dailyId == id { data.txs[i].dailyId = nil }
        data.dailyItems.removeAll { $0.id == id }
    }
    func isTicked(_ id: Int, on d: Date) -> Bool {
        let dd = day(d)
        return data.txs.contains { $0.dailyId == id && $0.date == dd }
    }
    func toggleDaily(_ id: Int, on d: Date) {
        let dd = day(d)
        if isTicked(id, on: dd) {
            data.txs.removeAll { $0.dailyId == id && $0.date == dd }
        } else if let it = data.dailyItems.first(where: { $0.id == id }) {
            addTx(date: dd, kind: "Expense", category: it.name, amount: it.amount, dailyId: id)
        }
    }

    // MARK: SMS import (same TID is never recorded twice)
    private func smsHash(_ s: String) -> String {
        let t = SmsParser.collapse(s).lowercased()
        var h: UInt64 = 1469598103934665603
        for b in t.utf8 { h = (h ^ UInt64(b)) &* 1099511628211 }
        return "h" + String(h, radix: 16)
    }

    func importSms(_ raw: String) -> SmsResult {
        var r = SmsParser.parse(raw)
        if !r.ok { return r }
        let key = r.tid.isEmpty ? smsHash(raw) : r.tid
        if data.smsRefs.contains(key) {
            r.ok = false
            r.duplicate = true
            r.note = "Already recorded."
            return r
        }
        data.smsRefs.append(key)
        addTx(date: r.stamp, kind: r.kind, category: r.category, amount: r.amount)
        if r.fee > 0 { addTx(date: r.stamp, kind: "Expense", category: "Airtel charges", amount: r.fee) }
        return r
    }

    func runSmsImport(_ raw: String) {
        let r = importSms(raw)
        smsNotice = SmsParser.describe(r)
    }

    /// moneytrack://sms?text=<the Airtel message>
    func handleURL(_ url: URL) {
        guard url.scheme == "moneytrack" else { return }
        guard let comps = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return }
        let text = comps.queryItems?.first(where: { $0.name == "text" })?.value ?? ""
        if text.isEmpty { return }
        if user == nil {
            pendingSms = text
        } else {
            runSmsImport(text)
        }
    }
}
