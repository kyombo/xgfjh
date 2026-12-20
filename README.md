# MoneyTrack for iPhone

The iPhone version of the MoneyTrack Windows app (SwiftUI, iOS 16+). Same rules, same numbers, same tabs.
Your data is stored privately on the phone (no MySQL server needed).

## What is the same as Windows
- Lamp login: pull the cord or tap a colour dot; the colour you leave it on becomes the colour of the whole app. "Remember username". Create account (salted PBKDF2 password hash). Each user sees only their own data.
- Dashboard: today's income / expenses (savings withdrawals count as money out) / left after spending, all-time available balance, spending today by category, last 6 months chart.
- Transactions: browse by month, add / edit / delete (entries made from Loans can only be deleted, which undoes the payment).
- Savings goals: progress fills from your total income. Savings: Deposit / Withdraw (recorded as income, category "Savings"), with "Goal reached" messages.
- Plans: progress = available balance vs cost, green Buy button at 100%, Mark as bought (with or without recording the expense).
- Loans: balance, progress, due date, Record payment (saved as an expense; warns if above your balance).
- Daily expenses: tick what you spent on a date (tick = expense, untick removes it).
- Telegram money coach: daily advice + instant warning over your daily limit; optional Claude API key for AI-written advice (same prompt as Windows).
- Phone SMS: Airtel Money parser with the same rules (deposit / withdraw / paid / bundle, charges saved separately, same TID never recorded twice).

## What is different on iPhone (iOS limits)
- No always-on background program: the Telegram coach checks while MoneyTrack is open and each time you open it. A daily phone reminder is scheduled at your alert time.
- SMS: the iPhone cannot run a listener. Paste a message on the Phone SMS tab, or set up a Shortcuts automation that opens `moneytrack://sms?text=<message>` for each new Airtel message (steps are shown on the tab).

## Build the app with GitHub (no Mac needed)
1. Create a new GitHub repository and upload everything from this folder (drag the files in, keep the folder structure).
   The hidden `.github/workflows/build-ios.yml` must be included. If it is missing, create the file `.github/workflows/build-ios.yml` on GitHub and paste in the contents of `BUILD_WORKFLOW.yml`.
2. Open the **Actions** tab > **Build MoneyTrack iPhone app** > **Run workflow** (it also runs on every push).
3. When it turns green, open the run and download the artifact **MoneyTrack-unsigned-ipa** (contains `MoneyTrack-unsigned.ipa`).
4. The .ipa is unsigned. Sign and install it on your iPhone with **Sideloadly** or **AltStore** using your Apple ID (a free Apple ID works; the app must be refreshed every 7 days), or open the project in Xcode on a Mac (`brew install xcodegen && xcodegen generate`) and press Run.

If the build fails, open the failed step in Actions and send me the red error lines.
