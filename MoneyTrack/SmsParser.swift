import Foundation

struct SmsResult {
    var ok = false
    var duplicate = false
    var kind = ""            // Income or Expense
    var category = ""
    var amount = 0.0
    var fee = 0.0
    var tid = ""
    var balance = ""
    var stamp = Date()
    var note = ""
}

/// Reads Airtel Money messages (deposit / withdraw / paid / bundle). Same rules as the Windows app.
/// Example: "PAID.TID 164202438639. UGX 6,000 to Data bundle  Mobile App Charge UGX 0. Bal UGX 40. 19-December-2026 04:59"
enum SmsParser {
    private static func first(_ pattern: String, in text: String, options: NSRegularExpression.Options = [.caseInsensitive]) -> [String]? {
        guard let re = try? NSRegularExpression(pattern: pattern, options: options) else { return nil }
        let ns = text as NSString
        guard let m = re.firstMatch(in: text, options: [], range: NSRange(location: 0, length: ns.length)) else { return nil }
        var groups: [String] = []
        for i in 0..<m.numberOfRanges {
            let r = m.range(at: i)
            if r.location == NSNotFound {
                groups.append("")
            } else {
                groups.append(ns.substring(with: r))
            }
        }
        return groups
    }

    private static func matches(_ pattern: String, in text: String) -> Bool {
        return text.range(of: pattern, options: [.regularExpression, .caseInsensitive]) != nil
    }

    private static func toDouble(_ s: String) -> Double {
        return Double(s.replacingOccurrences(of: ",", with: "")) ?? 0
    }

    static func collapse(_ s: String) -> String {
        let parts = s.components(separatedBy: .whitespacesAndNewlines).filter { !$0.isEmpty }
        return parts.joined(separator: " ")
    }

    static func parse(_ raw: String) -> SmsResult {
        var r = SmsResult()
        let t = collapse(raw)
        if t.isEmpty {
            r.note = "The message is empty."
            return r
        }
        let low = t.lowercased()

        if let g = first(#"TID\s*:?\s*(\d+)"#, in: t) { r.tid = g[1] }

        guard let am = first(#"UGX\s*([\d,]+(?:\.\d+)?)"#, in: t) else {
            r.note = "No amount (UGX ...) found in the message."
            return r
        }
        r.amount = toDouble(am[1])
        if r.amount <= 0 {
            r.note = "The amount is 0."
            return r
        }

        if let g = first(#"Charge\s*:?\s*(?:UGX)?\s*([\d,]+(?:\.\d+)?)"#, in: t) { r.fee = toDouble(g[1]) }
        if let g = first(#"Bal(?:ance)?\s*:?\s*UGX\s*([\d,]+(?:\.\d+)?)"#, in: t) { r.balance = g[1] }

        if let g = first(#"(\d{1,2}-[A-Za-z]+-\d{4} \d{1,2}:\d{2})"#, in: t) {
            let f = DateFormatter()
            f.locale = Locale(identifier: "en_US_POSIX")
            for fmt in ["d-MMMM-yyyy H:mm", "d-MMM-yyyy H:mm"] {
                f.dateFormat = fmt
                if let d = f.date(from: g[1]) { r.stamp = d; break }
            }
        }

        let trimSet = CharacterSet(charactersIn: " .")
        if low.contains("withdraw") {
            r.kind = "Expense"
            r.category = "Airtel withdrawal"
        } else if matches(#"\b(received|deposit|deposited|cash ?in|credited|refund)"#, in: low) {
            r.kind = "Income"
            r.category = "Airtel deposit"
            if let g = first(#"\bfrom\s+(.+?)\s*(?:\.\s|\sTID|\sBal|\son\s|$)"#, in: t) {
                let who = g[1].trimmingCharacters(in: trimSet)
                if !who.isEmpty { r.category = "Deposit from " + who }
            }
        } else if matches(#"\b(paid|sent|bought|purchase|purchased|payment)\b"#, in: low) {
            r.kind = "Expense"
            r.category = "Airtel payment"
            if let g = first(#"\b(?:to|for)\s+(.+?)\s*(?:Mobile App|Charge|Fee|Bal\b|\.\s|$)"#, in: t) {
                let who = g[1].trimmingCharacters(in: trimSet)
                if !who.isEmpty { r.category = who }
            }
        } else {
            r.note = "Not recognised as a deposit, withdrawal or payment."
            return r
        }
        if r.category.count > 100 { r.category = String(r.category.prefix(100)) }
        r.ok = true
        return r
    }

    static func describeCheck(_ r: SmsResult) -> String {
        if !r.ok { return "Not recognised: " + r.note }
        let f = DateFormatter()
        f.dateFormat = "dd MMM yyyy HH:mm"
        var s = "Understood as \(r.kind.lowercased()) \(money(r.amount)) - \(r.category)"
        s += " (" + f.string(from: r.stamp)
        if r.fee > 0 { s += ", charge " + money(r.fee) }
        if !r.balance.isEmpty { s += ", balance " + r.balance }
        if !r.tid.isEmpty { s += ", TID " + r.tid }
        return s + ")"
    }

    static func describe(_ r: SmsResult) -> String {
        if r.ok {
            var s = "Recorded \(r.kind.lowercased()) \(money(r.amount)) - \(r.category)"
            if r.fee > 0 { s += " (+ charge " + money(r.fee) + ")" }
            return s
        }
        if r.duplicate { return "Already recorded (skipped)." }
        return "Not recorded: " + r.note
    }
}
