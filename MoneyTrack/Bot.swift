import Foundation
import UserNotifications

extension CharacterSet {
    static let formSafe = CharacterSet(charactersIn: "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-._~")
}

enum Reminders {
    static func schedule(time: String) {
        let parts = time.split(separator: ":").compactMap { Int($0) }
        guard parts.count == 2 else { return }
        let hour = parts[0]
        let minute = parts[1]
        let center = UNUserNotificationCenter.current()
        center.requestAuthorization(options: [.alert, .sound]) { granted, _ in
            guard granted else { return }
            center.removePendingNotificationRequests(withIdentifiers: ["moneytrack.daily"])
            let content = UNMutableNotificationContent()
            content.title = "MoneyTrack"
            content.body = "Time for your daily money check-in. Open MoneyTrack to get today's advice."
            var dc = DateComponents()
            dc.hour = hour
            dc.minute = minute
            let trigger = UNCalendarNotificationTrigger(dateMatching: dc, repeats: true)
            center.add(UNNotificationRequest(identifier: "moneytrack.daily", content: content, trigger: trigger))
        }
    }
    static func cancel() {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: ["moneytrack.daily"])
    }
}

extension AppStore {
    // MARK: network helpers
    private func post(url: String, contentType: String, body: Data, headers: [String: String] = [:]) async throws -> Data {
        guard let u = URL(string: url) else { throw URLError(.badURL) }
        var req = URLRequest(url: u)
        req.httpMethod = "POST"
        req.timeoutInterval = 30
        req.setValue(contentType, forHTTPHeaderField: "Content-Type")
        for (k, v) in headers { req.setValue(v, forHTTPHeaderField: k) }
        req.httpBody = body
        let (d, _) = try await URLSession.shared.data(for: req)
        return d
    }

    private func enc(_ s: String) -> String {
        return s.addingPercentEncoding(withAllowedCharacters: .formSafe) ?? s
    }

    func logBot(_ s: String) {
        let f = DateFormatter()
        f.dateFormat = "HH:mm:ss"
        botLog = f.string(from: Date()) + "  " + s + "\n" + botLog
    }

    // MARK: Telegram
    /// returns "" when sent, otherwise the error text
    func sendTelegram(token: String, chat: String, text: String) async -> String {
        var t = text
        if t.count > 4000 { t = String(t.prefix(4000)) }
        let body = "chat_id=" + enc(chat.trimmingCharacters(in: .whitespaces)) + "&text=" + enc(t)
        do {
            let d = try await post(url: "https://api.telegram.org/bot" + token.trimmingCharacters(in: .whitespaces) + "/sendMessage",
                                   contentType: "application/x-www-form-urlencoded", body: Data(body.utf8))
            if let j = try? JSONSerialization.jsonObject(with: d) as? [String: Any] {
                if (j["ok"] as? Bool) == true { return "" }
                if let desc = j["description"] as? String { return desc }
            }
            return "Telegram did not accept the message."
        } catch {
            return "Could not reach Telegram: " + error.localizedDescription
        }
    }

    /// finds your chat id from the latest message you sent to the bot; returns (id, note)
    func findChatId(token: String) async -> (String, String) {
        do {
            let d = try await post(url: "https://api.telegram.org/bot" + token.trimmingCharacters(in: .whitespaces) + "/getUpdates",
                                   contentType: "application/x-www-form-urlencoded", body: Data())
            guard let j = try? JSONSerialization.jsonObject(with: d) as? [String: Any] else {
                return ("", "Telegram sent an answer I could not read.")
            }
            if let results = j["result"] as? [[String: Any]] {
                for u in results.reversed() {
                    for key in ["message", "channel_post", "edited_message"] {
                        if let m = u[key] as? [String: Any], let c = m["chat"] as? [String: Any], let id = c["id"] as? NSNumber {
                            return (id.stringValue, "")
                        }
                    }
                }
                return ("", "No messages found. Open your bot in Telegram, press Start (or send it any message), then try again.")
            }
            if let desc = j["description"] as? String { return ("", desc) }
            return ("", "No messages found. Open your bot in Telegram, press Start (or send it any message), then try again.")
        } catch {
            return ("", "Could not reach Telegram: " + error.localizedDescription)
        }
    }

    // MARK: Claude (optional)
    private func askClaude(key: String, model: String, facts: String) async -> String {
        let system = "You are MoneyTrack's friendly money coach, writing on Telegram. " +
            "Write ONE short message in plain text (no markdown, at most 110 words) in simple English. All amounts are UGX. " +
            "Use only the numbers you are given and never invent figures. " +
            "Start with a one-line check-in, then give 2 or 3 concrete saving actions for today based on the data " +
            "(how much to move into savings, which spending to trim, which goal or loan to put first). " +
            "Be encouraging and never shaming. Do not give investment advice."
        let payload: [String: Any] = [
            "model": model,
            "max_tokens": 500,
            "system": system,
            "messages": [["role": "user", "content": facts]]
        ]
        guard let body = try? JSONSerialization.data(withJSONObject: payload) else { return "" }
        do {
            let d = try await post(url: "https://api.anthropic.com/v1/messages", contentType: "application/json", body: body,
                                   headers: ["x-api-key": key.trimmingCharacters(in: .whitespaces), "anthropic-version": "2023-06-01"])
            guard let j = try? JSONSerialization.jsonObject(with: d) as? [String: Any] else { return "" }
            if let arr = j["content"] as? [[String: Any]] {
                var s = ""
                for it in arr {
                    if let t = it["text"] as? String { s += t }
                }
                return s.trimmingCharacters(in: .whitespacesAndNewlines)
            }
            if let e = j["error"] as? [String: Any], let m = e["message"] as? String {
                logBot("AI error: " + m)
            }
        } catch {
            logBot("AI unavailable: " + error.localizedDescription)
        }
        return ""
    }

    // MARK: advice (same rules as the Windows app)
    private func round100(_ v: Double) -> Double {
        if v < 0 { return 0 }
        return (v / 100.0).rounded(.down) * 100.0
    }

    func buildAdvice() async -> String {
        let now = Date()
        let td = inOut(today, tomorrow)
        let ms = monthStart(now)
        let mo = inOut(ms, addMonths(ms, 1))
        let all = totals()
        let incAll = all.inc
        let bal = balance

        // this week's spending by category
        let weekStart = cal.date(byAdding: .day, value: -6, to: today) ?? today
        var wk: [String: Double] = [:]
        var weekTotal = 0.0
        for t in data.txs where t.kind == "Expense" && t.date >= weekStart {
            wk[t.category, default: 0] += t.amount
            weekTotal += t.amount
        }
        var topCat = ""
        var topAmt = 0.0
        for (k, v) in wk where v > topAmt { topCat = k; topAmt = v }

        // goals: progress comes from total income
        var goalLine = ""
        var bestRemain = -1.0
        for g in data.goals.sorted(by: { $0.id < $1.id }) {
            if g.target > 0 && incAll < g.target {
                let remain = g.target - incAll
                if bestRemain < 0 || remain < bestRemain {
                    bestRemain = remain
                    let pct = Int((incAll / g.target * 100.0).rounded(.down))
                    goalLine = "Closest goal: \(g.name) is \(pct)% funded, \(money(remain)) to go."
                }
            }
        }

        // plans: progress comes from available balance
        var planLine = ""
        let openPlans = data.plans.filter { !$0.bought }.sorted { $0.id < $1.id }
        for p in openPlans.prefix(3) {
            var pct = 0
            if p.cost > 0 && bal > 0 { pct = Int(min(100.0, (bal / p.cost * 100.0).rounded(.down))) }
            planLine += (planLine.isEmpty ? "Plans: " : ", ") + "\(p.name) \(pct)%" + (pct >= 100 ? " (ready to buy)" : "")
        }

        // loans
        var loanLine = ""
        let openLoans = data.loans.filter { $0.paid < $0.total }.sorted { a, b in
            switch (a.dueDate, b.dueDate) {
            case let (x?, y?): return x < y
            case (_?, nil): return true
            case (nil, _?): return false
            default: return a.id < b.id
            }
        }
        for l in openLoans.prefix(3) {
            let left = l.total - l.paid
            var dueTxt = ""
            if let d = l.dueDate {
                let days = daysFromToday(d)
                dueTxt = days >= 0 ? ", due in \(days) days" : ", overdue"
            }
            loanLine += (loanLine.isEmpty ? "Loans: " : "; ") + "\(l.lender) \(money(left)) left" + dueTxt
        }

        let lim = data.bot.limit
        let df = DateFormatter()
        df.dateFormat = "dd MMM yyyy"

        var f = "Date: " + df.string(from: now) + "\n"
        f += "Today: money in " + money(td.inc) + ", money out " + money(td.out) + ".\n"
        f += "This month so far: money in " + money(mo.inc) + ", money out " + money(mo.out) + ".\n"
        f += "Available balance (all time): " + money(bal) + ".\n"
        if lim > 0 { f += "Daily spending limit set by the user: " + money(lim) + ".\n" }
        var weekLine = "Spending in the last 7 days: \(money(weekTotal))"
        if !topCat.isEmpty { weekLine += ", biggest category \(topCat) \(money(topAmt))" }
        f += weekLine + ".\n"
        if !goalLine.isEmpty { f += goalLine + "\n" }
        if !planLine.isEmpty { f += planLine + " (percent of cost covered by the balance).\n" }
        if !loanLine.isEmpty { f += loanLine + ".\n" }

        let key = data.bot.aiKey
        if !key.isEmpty {
            let model = data.bot.aiModel.isEmpty ? "claude-sonnet-5-5" : data.bot.aiModel
            let ai = await askClaude(key: key, model: model, facts: f)
            if !ai.isEmpty { return ai }
        }

        // built-in rules (also the fallback when the AI is unavailable)
        let short = DateFormatter()
        short.dateFormat = "dd MMM"
        var lines: [String] = []
        lines.append("MoneyTrack check-in - " + short.string(from: now))
        lines.append("Today: in " + money(td.inc) + ", out " + money(td.out) + ".")
        lines.append("Available balance: " + money(bal) + ".")
        if lim > 0 {
            if td.out > lim {
                lines.append("You are over your daily limit of " + money(lim) + " by " + money(td.out - lim) + ". Pause non-essential spending.")
            } else {
                lines.append("You still have " + money(lim - td.out) + " under your daily limit of " + money(lim) + ".")
            }
        }
        let leftToday = td.inc - td.out
        if leftToday > 0 {
            let half = round100(leftToday / 2.0)
            if half > 0 {
                lines.append("You have " + money(leftToday) + " left today. Move at least " + money(half) + " into Savings now.")
            } else {
                lines.append("You have " + money(leftToday) + " left today. Even a small amount into Savings builds the habit.")
            }
        } else if bal > 0 {
            lines.append("Spending is ahead of income today. Keep tomorrow to needs only, and set aside " + money(round100(bal / 10.0)) + " (10% of your balance) as savings.")
        } else {
            lines.append("Your balance is empty. Spend only on needs and save the first UGX 1,000 of your next income.")
        }
        if !topCat.isEmpty {
            let saves = money(round100(topAmt / 10.0))
            lines.append("Biggest spend this week: \(topCat) (\(money(topAmt))). Trimming it by 10% saves \(saves).")
        }
        if !goalLine.isEmpty { lines.append(goalLine) }
        if !planLine.isEmpty { lines.append(planLine + ".") }
        if !loanLine.isEmpty { lines.append(loanLine + ".") }
        return lines.joined(separator: "\n")
    }

    // MARK: scheduler: runs while the app is open (every 30 s) and whenever it comes to the front
    func botTick() async {
        guard user != nil, data.bot.enabled, !botBusy else { return }
        let token = data.bot.token
        let chat = data.bot.chat
        if token.isEmpty || chat.isEmpty { return }
        botBusy = true
        defer { botBusy = false }

        let df = DateFormatter()
        df.dateFormat = "yyyy-MM-dd"
        let todayStr = df.string(from: Date())

        let lim = data.bot.limit
        if lim > 0 && data.bot.lastLimit != todayStr {
            let out = todayInOut().out
            if out > lim {
                data.bot.lastLimit = todayStr
                let err = await sendTelegram(token: token, chat: chat,
                    text: "Spending alert: you have spent " + money(out) + " today, over your limit of " + money(lim) + ". Pause non-essential spending and move what you can into Savings.")
                logBot(err.isEmpty ? "Limit alert sent." : "Limit alert failed: " + err)
                return
            }
        }

        let parts = data.bot.time.split(separator: ":").compactMap { Int($0) }
        if parts.count == 2 && data.bot.lastAdvice != todayStr {
            let c = cal.dateComponents([.hour, .minute], from: Date())
            let nowMin = (c.hour ?? 0) * 60 + (c.minute ?? 0)
            if nowMin >= parts[0] * 60 + parts[1] {
                data.bot.lastAdvice = todayStr
                let advice = await buildAdvice()
                let err = await sendTelegram(token: token, chat: chat, text: advice)
                logBot(err.isEmpty ? "Daily advice sent." : "Daily advice failed: " + err)
            }
        }
    }
}
