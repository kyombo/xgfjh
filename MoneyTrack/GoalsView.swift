import SwiftUI

struct GoalsView: View {
    @EnvironmentObject var store: AppStore
    @State private var sheet: EditTarget<Goal>? = nil

    var body: some View {
        let income = store.totals().inc
        return NavigationStack {
            ScrollView {
                VStack(spacing: 12) {
                    if store.data.goals.isEmpty {
                        Text("No goals yet. Tap + to add one.").foregroundColor(T.muted).padding(.top, 40)
                    }
                    ForEach(store.data.goals.sorted { $0.id < $1.id }) { g in
                        GoalCard(goal: g, income: income)
                            .onTapGesture { sheet = EditTarget(item: g) }
                    }
                }
                .padding(14)
            }
            .background(T.bg)
            .navigationTitle("Savings goals")
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button { sheet = EditTarget(item: nil) } label: { Image(systemName: "plus.circle.fill") }
                }
            }
            .sheet(item: $sheet) { t in GoalEditor(existing: t.item) }
        }
    }
}

struct GoalCard: View {
    @EnvironmentObject var store: AppStore
    var goal: Goal
    var income: Double

    var body: some View {
        let saved = min(income, goal.target)
        let pct = goal.target > 0 ? saved / goal.target * 100.0 : 0
        var dtext = "No deadline"
        if pct >= 100 {
            dtext = "Goal reached"
        } else if let d = goal.deadline {
            let days = store.daysFromToday(d)
            let f = DateFormatter()
            f.dateFormat = "dd MMM yyyy"
            dtext = "Due " + f.string(from: d) + "   -   " + (days >= 0 ? "\(days) days left" : "overdue")
        }
        let done = pct >= 100
        return VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(goal.name).font(.system(size: 17, weight: .bold)).foregroundColor(T.ink).lineLimit(1)
                Spacer()
                Text(String(format: "%.0f%%", pct)).font(.system(size: 18, weight: .bold)).foregroundColor(done ? store.accent.color : T.info)
            }
            Text(money(saved) + "  of  " + money(goal.target)).font(.system(size: 14)).foregroundColor(T.muted)
            SlimBar(value: pct, color: done ? store.accent.color : T.info)
            Text(dtext).font(.system(size: 13)).foregroundColor(T.muted)
            if let dly = goal.daily, dly > 0, !done {
                Text("Daily saving plan: " + money(dly)).font(.system(size: 13, weight: .semibold)).foregroundColor(T.ink)
            }
        }
        .card()
    }
}

struct GoalEditor: View {
    @EnvironmentObject var store: AppStore
    @Environment(\.dismiss) private var dismiss
    var existing: Goal?

    @State private var name = ""
    @State private var target = ""
    @State private var daily = ""
    @State private var hasDeadline = false
    @State private var deadline = Date()
    @State private var error = ""
    @State private var askDelete = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Goal name", text: $name)
                    TextField("Target amount", text: $target).keyboardType(.decimalPad)
                    TextField("Daily saving plan (optional)", text: $daily).keyboardType(.decimalPad)
                    Toggle("Deadline", isOn: $hasDeadline)
                    if hasDeadline { DatePicker("Due date", selection: $deadline, displayedComponents: .date) }
                }
                if !error.isEmpty { Section { Text(error).foregroundColor(T.danger) } }
                if existing != nil {
                    Section { Button("Delete goal", role: .destructive) { askDelete = true } }
                }
            }
            .navigationTitle(existing == nil ? "New goal" : "Edit goal")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button(existing == nil ? "Save" : "Update") { save() } }
            }
            .confirmationDialog("Delete this goal?", isPresented: $askDelete, titleVisibility: .visible) {
                Button("Delete", role: .destructive) {
                    if let e = existing { store.deleteGoal(e.id) }
                    dismiss()
                }
            }
            .onAppear {
                if let e = existing {
                    name = e.name
                    target = inputText(e.target)
                    daily = e.daily.map { inputText($0) } ?? ""
                    if let d = e.deadline { hasDeadline = true; deadline = d }
                }
            }
        }
    }

    private func save() {
        let n = name.trimmingCharacters(in: .whitespaces)
        if n.isEmpty { error = "Enter a goal name."; return }
        guard let t = parseAmount(target), t > 0 else { error = "Target must be greater than 0."; return }
        var dy: Double? = nil
        if let v = parseAmount(daily), v > 0 { dy = v }
        let dl: Date? = hasDeadline ? deadline : nil
        if let e = existing {
            store.updateGoal(e.id, name: n, target: t, deadline: dl, daily: dy)
        } else {
            store.addGoal(name: n, target: t, deadline: dl, daily: dy)
        }
        dismiss()
    }
}
