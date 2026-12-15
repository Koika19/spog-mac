import Foundation
import Combine
import PlannerCore

final class PlannerStore: ObservableObject {
    @Published private(set) var items: [PlannerItem] {
        didSet { save() }
    }

    private let defaults: UserDefaults
    private let storageKey = "spog.semester-planner.items.v1"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        if let data = defaults.data(forKey: storageKey),
           let saved = try? JSONDecoder().decode([PlannerItem].self, from: data) {
            items = saved
        } else {
            items = Self.sampleItems()
        }
    }

    func add(_ item: PlannerItem) {
        items.append(item)
    }

    func toggle(_ item: PlannerItem) {
        guard let index = items.firstIndex(where: { $0.id == item.id }) else { return }
        items[index].status = items[index].status == .done ? .todo : .done
    }

    func remove(_ item: PlannerItem) {
        items.removeAll { $0.id == item.id }
    }

    private func save() {
        guard let data = try? JSONEncoder().encode(items) else { return }
        defaults.set(data, forKey: storageKey)
    }

    private static func sampleItems() -> [PlannerItem] {
        let calendar = Calendar.current
        let now = Date()
        return [
            PlannerItem(
                title: "Подготовить вопросы к семинару",
                course: "Введение в экономику",
                kind: .test,
                dueDate: calendar.date(byAdding: .day, value: 1, to: now) ?? now,
                status: .doing
            ),
            PlannerItem(
                title: "Сдать черновик работы",
                course: "История",
                kind: .coursework,
                dueDate: calendar.date(byAdding: .day, value: 4, to: now) ?? now
            )
        ]
    }
}
