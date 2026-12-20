import SwiftUI

struct DailyView: View {
    @EnvironmentObject var store: AppStore
    @State private var date = Date()
    @State private var sheet: EditTarget<DailyItem>? = nil

    var body: some View {
        List {
            Section {
                DatePicker("Spent on", selection: $date, displayedComponents: .date)
                Text("Tick what you spent on the chosen date. Each tick records an expense; unticking removes it.")
                    .font(.footnote).foregroundColor(T.muted)
            }
            Section("Your usual items") {
                if store.data.dailyItems.isEmpty {
                    Text("No items yet. Tap + to add Transport, Lunch...").foregroundColor(T.muted)
                }
                ForEach(store.data.dailyItems) { it in
                    let on = store.isTicked(it.id, on: date)
                    HStack {
                        Button {
                            store.toggleDaily(it.id, on: date)
                        } label: {
                            Image(systemName: on ? "checkmark.circle.fill" : "circle")
                                .font(.system(size: 24))
                                .foregroundColor(on ? store.accent.color : T.muted)
                        }
                        .buttonStyle(.borderless)
                        Text(it.name).font(.system(size: 16))
                        Spacer()
                        Text(money(it.amount)).font(.system(size: 15, weight: .semibold))
                        Button { sheet = EditTarget(item: it) } label: { Image(systemName: "pencil") }
                            .buttonStyle(.borderless)
                    }
                }
            }
        }
        .navigationTitle("Daily expenses")
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Button { sheet = EditTarget(item: nil) } label: { Image(systemName: "plus.circle.fill") }
            }
        }
        .sheet(item: $sheet) { t in DailyEditor(existing: t.item) }
    }
}

struct DailyEditor: View {
    @EnvironmentObject var store: AppStore
    @Environment(\.dismiss) private var dismiss
    var existing: DailyItem?

    @State private var name = ""
    @State private var amount = ""
    @State private var error = ""
    @State private var askDelete = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Item (Transport, Lunch...)", text: $name)
                    TextField("Usual amount", text: $amount).keyboardType(.decimalPad)
                }
                if !error.isEmpty { Section { Text(error).foregroundColor(T.danger) } }
                if existing != nil {
                    Section { Button("Delete item", role: .destructive) { askDelete = true } }
                }
            }
            .navigationTitle(existing == nil ? "New item" : "Edit item")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button(existing == nil ? "Save" : "Update") { save() } }
            }
            .confirmationDialog("Delete this item?", isPresented: $askDelete, titleVisibility: .visible) {
                Button("Delete", role: .destructive) {
                    if let e = existing { store.deleteDaily(e.id) }
                    dismiss()
                }
            }
            .onAppear {
                if let e = existing { name = e.name; amount = inputText(e.amount) }
            }
        }
    }

    private func save() {
        let n = name.trimmingCharacters(in: .whitespaces)
        if n.isEmpty { error = "Enter an item name."; return }
        guard let a = parseAmount(amount), a > 0 else { error = "Enter an amount greater than 0."; return }
        if let e = existing { store.updateDaily(e.id, name: n, amount: a) } else { store.addDaily(name: n, amount: a) }
        dismiss()
    }
}
