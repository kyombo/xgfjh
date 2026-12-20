import SwiftUI

struct BotView: View {
    @EnvironmentObject var store: AppStore

    @State private var token = ""
    @State private var chat = ""
    @State private var limit = ""
    @State private var alertTime = Date()
    @State private var enabled = false
    @State private var aiKey = ""
    @State private var aiModel = "claude-sonnet-5-5"
    @State private var status = ""
    @State private var busy = false

    private var timeString: String {
        let f = DateFormatter()
        f.dateFormat = "HH:mm"
        return f.string(from: alertTime)
    }

    var body: some View {
        Form {
            Section("Telegram bot") {
                TextField("Bot token (from @BotFather)", text: $token)
                    .textInputAutocapitalization(.never).autocorrectionDisabled()
                HStack {
                    TextField("Chat ID", text: $chat)
                        .textInputAutocapitalization(.never).autocorrectionDisabled().keyboardType(.numbersAndPunctuation)
                    Button("Find my chat ID") { Task { await findChat() } }
                        .buttonStyle(.bordered).controlSize(.small).disabled(busy || token.isEmpty)
                }
                TextField("Daily spending limit (0 = off)", text: $limit).keyboardType(.decimalPad)
                DatePicker("Alert time", selection: $alertTime, displayedComponents: .hourAndMinute)
                Toggle("Send alerts automatically", isOn: $enabled)
            }
            Section("Claude AI (optional)") {
                SecureField("Claude API key", text: $aiKey).textInputAutocapitalization(.never).autocorrectionDisabled()
                TextField("Model", text: $aiModel).textInputAutocapitalization(.never).autocorrectionDisabled()
                Text("With a key, the advice is written by Claude (your totals, goal and loan names are sent to Anthropic). Without it, built-in rules write the advice.")
                    .font(.footnote).foregroundColor(T.muted)
            }
            Section {
                Button("Save settings") { save() }
                Button("Send test") { Task { await sendTest() } }.disabled(busy)
                Button("Send advice now") { Task { await sendAdviceNow() } }.disabled(busy)
                if !status.isEmpty { Text(status).font(.footnote).foregroundColor(T.muted) }
            }
            Section("How it works") {
                Text("1. In Telegram open @BotFather, send /newbot and copy the token.\n2. Paste it above, open your bot in Telegram and press Start.\n3. Press Find my chat ID, then Save settings.\n4. Press Send test.\n\nOn iPhone the coach checks your spending while MoneyTrack is open (and each time you open it). It sends the daily advice after your alert time and an instant warning when you pass your daily limit. A daily phone reminder is also scheduled at your alert time so you remember to open the app.")
                    .font(.footnote).foregroundColor(T.muted)
            }
            if !store.botLog.isEmpty {
                Section("Log") {
                    Text(store.botLog).font(.system(size: 12, design: .monospaced))
                }
            }
        }
        .navigationTitle("Telegram bot")
        .onAppear { load() }
    }

    private func load() {
        let b = store.data.bot
        token = b.token
        chat = b.chat
        limit = b.limit > 0 ? inputText(b.limit) : ""
        enabled = b.enabled
        aiKey = b.aiKey
        aiModel = b.aiModel
        let parts = b.time.split(separator: ":").compactMap { Int($0) }
        if parts.count == 2 {
            var c = Calendar.current.dateComponents([.year, .month, .day], from: Date())
            c.hour = parts[0]
            c.minute = parts[1]
            if let d = Calendar.current.date(from: c) { alertTime = d }
        }
    }

    private func save() {
        store.data.bot.token = token.trimmingCharacters(in: .whitespaces)
        store.data.bot.chat = chat.trimmingCharacters(in: .whitespaces)
        store.data.bot.limit = parseAmount(limit) ?? 0
        store.data.bot.time = timeString
        store.data.bot.enabled = enabled
        store.data.bot.aiKey = aiKey.trimmingCharacters(in: .whitespaces)
        store.data.bot.aiModel = aiModel.trimmingCharacters(in: .whitespaces)
        if enabled { Reminders.schedule(time: timeString) } else { Reminders.cancel() }
        status = "Settings saved."
    }

    private func findChat() async {
        busy = true
        let r = await store.findChatId(token: token)
        busy = false
        if r.0.isEmpty { status = r.1 } else { chat = r.0; status = "Chat ID found: " + r.0 + ". Press Save settings." }
    }

    private func sendTest() async {
        busy = true
        let err = await store.sendTelegram(token: token, chat: chat, text: "MoneyTrack test: your coach is connected.")
        busy = false
        status = err.isEmpty ? "Test message sent." : err
        store.logBot(status)
    }

    private func sendAdviceNow() async {
        busy = true
        status = "Writing advice..."
        let text = await store.buildAdvice()
        let err = await store.sendTelegram(token: token, chat: chat, text: text)
        busy = false
        status = err.isEmpty ? "Advice sent." : err
        store.logBot(status)
    }
}
