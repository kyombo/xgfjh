import SwiftUI
import UIKit

struct SmsView: View {
    @EnvironmentObject var store: AppStore
    @State private var text = ""
    @State private var result = ""

    var body: some View {
        Form {
            Section("Paste an Airtel Money message") {
                TextEditor(text: $text).frame(minHeight: 110)
                HStack(spacing: 12) {
                    Button("Check") {
                        result = SmsParser.describeCheck(SmsParser.parse(text))
                    }
                    .buttonStyle(.bordered)
                    Button("Record it") {
                        let r = store.importSms(text)
                        result = SmsParser.describe(r)
                        if r.ok { text = "" }
                    }
                    .buttonStyle(.borderedProminent)
                    Button("Paste") {
                        if let s = UIPasteboard.general.string { text = s }
                    }
                    .buttonStyle(.bordered)
                }
                if !result.isEmpty { Text(result).font(.footnote).foregroundColor(T.muted) }
                Text("Deposits become income; withdrawals, payments and bundles become expenses; Airtel charges are saved as a separate expense. The same TID is never recorded twice.")
                    .font(.footnote).foregroundColor(T.muted)
            }
            Section("Record messages automatically (iPhone Shortcuts)") {
                Text("1. Open the Shortcuts app > Automation > + > Message.\n2. Sender: AirtelMoney (or the number the messages come from). Choose Run Immediately.\n3. New blank automation. Add the action URL Encode and give it the Shortcut Input (the message).\n4. Add a URL action with:\n   moneytrack://sms?text=  followed by the URL Encoded Text.\n5. Add the action Open URLs.\n\nEach new Airtel message then opens MoneyTrack and records itself. If you are signed out, it is recorded as soon as you sign in.")
                    .font(.footnote).foregroundColor(T.muted)
            }
            Section("Example message") {
                Text("PAID.TID 164202438639. UGX 6,000 to Data bundle  Mobile App Charge UGX 0. Bal UGX 40. 19-December-2026 04:59")
                    .font(.system(size: 12, design: .monospaced))
                Button("Use this example") {
                    text = "PAID.TID 164202438639. UGX 6,000 to Data bundle  Mobile App Charge UGX 0. Bal UGX 40. 19-December-2026 04:59"
                }
            }
        }
        .navigationTitle("Phone SMS")
    }
}
