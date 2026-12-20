import Foundation

struct Tx: Codable, Identifiable, Hashable {
    var id: Int
    var date: Date
    var kind: String          // Income | Expense | Saving
    var category: String
    var amount: Double
    var goalId: Int? = nil
    var loanId: Int? = nil
    var dailyId: Int? = nil
}

struct Goal: Codable, Identifiable, Hashable {
    var id: Int
    var name: String
    var target: Double
    var deadline: Date? = nil
    var daily: Double? = nil
}

struct Plan: Codable, Identifiable, Hashable {
    var id: Int
    var name: String
    var cost: Double
    var bought: Bool = false
}

struct Loan: Codable, Identifiable, Hashable {
    var id: Int
    var lender: String
    var total: Double
    var paid: Double = 0
    var dueDate: Date? = nil
}

struct DailyItem: Codable, Identifiable, Hashable {
    var id: Int
    var name: String
    var amount: Double
}

struct BotSettings: Codable {
    var token: String = ""
    var chat: String = ""
    var limit: Double = 0
    var time: String = "20:00"
    var enabled: Bool = false
    var aiKey: String = ""
    var aiModel: String = "claude-sonnet-5-5"
    var lastLimit: String = ""
    var lastAdvice: String = ""
}

struct UserData: Codable {
    var nextId: Int = 1
    var txs: [Tx] = []
    var goals: [Goal] = []
    var plans: [Plan] = []
    var loans: [Loan] = []
    var dailyItems: [DailyItem] = []
    var smsRefs: [String] = []
    var bot: BotSettings = BotSettings()
}

struct Account: Codable {
    var username: String
    var salt: String      // base64
    var hash: String      // base64 PBKDF2-HMAC-SHA256
}

struct MonthPoint: Identifiable {
    var id: Int
    var label: String
    var income: Double
    var expense: Double
}

struct CatTotal: Identifiable {
    var id: String { name }
    var name: String
    var total: Double
}

struct EditTarget<T>: Identifiable {
    let id = UUID()
    let item: T?
}

enum Cats {
    static let expense = ["Food", "Transport", "Rent", "Bills", "Airtime/Data", "Shopping", "Health", "Education", "Entertainment", "Loan payment", "Other"]
    static let income = ["Savings", "Salary", "Business", "Gift", "Other"]
    static let saving = ["Daily saving", "Emergency fund", "Other"]
    static func list(for kind: String) -> [String] {
        switch kind {
        case "Income": return income
        case "Saving": return saving
        default: return expense
        }
    }
}
