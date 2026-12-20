import SwiftUI

struct StatCard: View {
    var title: String
    var value: String
    var sub: String
    var color: Color
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Capsule().fill(color).frame(width: 26, height: 4)
            Text(title).font(.system(size: 11, weight: .bold)).foregroundColor(T.muted)
            Text(value).font(.system(size: 20, weight: .bold)).foregroundColor(T.ink).minimumScaleFactor(0.6).lineLimit(1)
            Text(sub).font(.system(size: 11)).foregroundColor(T.muted)
        }
        .card()
    }
}

struct DashboardView: View {
    @EnvironmentObject var store: AppStore

    var body: some View {
        let t = store.todayInOut()
        let left = t.inc - t.out
        let cats = store.todayCategories()
        let series = store.monthlySeries()
        let todayTotal = cats.reduce(0.0) { $0 + $1.total }
        let top = cats.first?.total ?? 1
        let maxMonth = max(1.0, series.map { max($0.income, $0.expense) }.max() ?? 1)

        return NavigationStack {
            ScrollView {
                VStack(spacing: 12) {
                    HStack(spacing: 12) {
                        StatCard(title: "INCOME", value: money(t.inc), sub: "Money in today", color: store.accent.color)
                        StatCard(title: "EXPENSES", value: money(t.out), sub: "Money out today", color: T.danger)
                    }
                    HStack(spacing: 12) {
                        StatCard(title: "SAVED", value: (left < 0 ? "- " : "") + money(abs(left)), sub: "Left after today's spending", color: T.info)
                        StatCard(title: "AVAILABLE BALANCE", value: money(store.balance), sub: "All time, after savings", color: T.warn)
                    }

                    VStack(alignment: .leading, spacing: 10) {
                        Text("Spending today").font(.system(size: 17, weight: .bold)).foregroundColor(T.ink)
                        if cats.isEmpty {
                            Text("No spending today").foregroundColor(T.muted).font(.system(size: 14))
                        }
                        ForEach(cats) { c in
                            VStack(alignment: .leading, spacing: 4) {
                                HStack {
                                    Text(c.name).font(.system(size: 14)).foregroundColor(T.ink)
                                    Spacer()
                                    Text(money(c.total)).font(.system(size: 14, weight: .semibold)).foregroundColor(T.ink)
                                }
                                SlimBar(value: c.total / top * 100.0, color: store.accent.color)
                            }
                        }
                        HStack {
                            Spacer()
                            Text("Total today:   " + money(todayTotal)).font(.system(size: 15, weight: .semibold)).foregroundColor(T.ink)
                        }
                    }
                    .card()

                    VStack(alignment: .leading, spacing: 10) {
                        Text("Last 6 months").font(.system(size: 17, weight: .bold)).foregroundColor(T.ink)
                        HStack(alignment: .bottom, spacing: 10) {
                            ForEach(series) { m in
                                VStack(spacing: 4) {
                                    HStack(alignment: .bottom, spacing: 3) {
                                        RoundedRectangle(cornerRadius: 3).fill(store.accent.color)
                                            .frame(width: 12, height: max(2, CGFloat(m.income / maxMonth) * 120))
                                        RoundedRectangle(cornerRadius: 3).fill(T.danger)
                                            .frame(width: 12, height: max(2, CGFloat(m.expense / maxMonth) * 120))
                                    }
                                    .frame(height: 124, alignment: .bottom)
                                    Text(m.label).font(.system(size: 11)).foregroundColor(T.muted)
                                }
                                .frame(maxWidth: .infinity)
                            }
                        }
                        HStack(spacing: 14) {
                            HStack(spacing: 5) { Circle().fill(store.accent.color).frame(width: 8, height: 8); Text("Income").font(.system(size: 12)).foregroundColor(T.muted) }
                            HStack(spacing: 5) { Circle().fill(T.danger).frame(width: 8, height: 8); Text("Expenses").font(.system(size: 12)).foregroundColor(T.muted) }
                            Spacer()
                            Text("Peak " + shortNum(maxMonth)).font(.system(size: 12)).foregroundColor(T.muted)
                        }
                    }
                    .card()
                }
                .padding(14)
            }
            .background(T.bg)
            .navigationTitle("Dashboard")
        }
    }
}
