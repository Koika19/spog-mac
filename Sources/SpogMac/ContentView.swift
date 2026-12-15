import PlannerCore
import SwiftUI

struct ContentView: View {
    @StateObject private var store = PlannerStore()
    @State private var showingAddItem = false

    private var todayItems: [PlannerItem] {
        PlannerSchedule.today(in: store.items)
    }

    private var weekItems: [PlannerItem] {
        PlannerSchedule.thisWeek(in: store.items)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    localized("app.title").font(.largeTitle)
                    localized("app.subtitle").foregroundColor(.secondary)
                }
                Spacer()
                Button(action: { showingAddItem = true }) {
                    HStack {
                        Image(systemName: "plus")
                        localized("add.item")
                    }
                }
            }

            List {
                Section(header: localized("section.today")) {
                    if todayItems.isEmpty {
                        localized("empty.today").foregroundColor(.secondary)
                    } else {
                        ForEach(todayItems) { item in row(for: item) }
                    }
                }

                Section(header: localized("section.week")) {
                    if weekItems.isEmpty {
                        localized("empty.week").foregroundColor(.secondary)
                    } else {
                        ForEach(weekItems) { item in row(for: item) }
                    }
                }

                Section(header: localized("section.all")) {
                    ForEach(store.items.sorted { $0.dueDate < $1.dueDate }) { item in
                        row(for: item)
                    }
                }
            }
        }
        .padding(24)
        .frame(minWidth: 620, minHeight: 440)
        .sheet(isPresented: $showingAddItem) {
            AddPlannerItemView(isPresented: $showingAddItem) { store.add($0) }
        }
    }

    private func row(for item: PlannerItem) -> some View {
        HStack(spacing: 10) {
            Button(action: { store.toggle(item) }) {
                Image(systemName: item.status == .done ? "checkmark.circle.fill" : "circle")
            }
            .buttonStyle(PlainButtonStyle())
            .help(localized("toggle.status"))

            VStack(alignment: .leading, spacing: 3) {
                Text(item.title)
                HStack(spacing: 6) {
                    Text(item.course)
                    Text("·")
                    localized("kind.\(item.kind.rawValue)")
                    Text("·")
                    Text(item.dueDate, style: .date)
                }
                .font(.caption)
                .foregroundColor(.secondary)
            }
            Spacer()
            localized("status.\(item.status.rawValue)")
                .font(.caption)
                .foregroundColor(item.status == .done ? .secondary : .primary)
            Button(action: { store.remove(item) }) {
                Image(systemName: "trash")
            }
            .buttonStyle(PlainButtonStyle())
            .help(localized("delete.item"))
        }
        .padding(.vertical, 3)
    }

    private func localized(_ key: String) -> Text {
        Text(LocalizedStringKey(key), bundle: .module)
    }
}
