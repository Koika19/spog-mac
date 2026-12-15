import PlannerCore
import SwiftUI

struct AddPlannerItemView: View {
    @Binding var isPresented: Bool
    let onSave: (PlannerItem) -> Void

    @State private var title = ""
    @State private var course = ""
    @State private var kind: PlannerItem.Kind = .exam
    @State private var status: PlannerItem.Status = .todo
    @State private var dueDate = Date()

    private var canSave: Bool {
        !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        !course.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("add.title", bundle: .module).font(.title2)
            TextField(localized("field.title"), text: $title)
            TextField(localized("field.course"), text: $course)
            Picker(selection: $kind, label: localized("field.kind")) {
                ForEach(PlannerItem.Kind.allCases) { value in
                    Text("kind.\(value.rawValue)", bundle: .module).tag(value)
                }
            }
            DatePicker(localized("field.due"), selection: $dueDate, displayedComponents: .date)
            Picker(selection: $status, label: localized("field.status")) {
                ForEach(PlannerItem.Status.allCases) { value in
                    Text("status.\(value.rawValue)", bundle: .module).tag(value)
                }
            }
            HStack {
                Spacer()
                Button(action: { isPresented = false }) {
                    localized("button.cancel")
                }
                Button(action: save) {
                    localized("button.save")
                }
                .disabled(!canSave)
            }
        }
        .padding(24)
        .frame(width: 420)
    }

    private func save() {
        guard canSave else { return }
        let item = PlannerItem(
            title: title.trimmingCharacters(in: .whitespacesAndNewlines),
            course: course.trimmingCharacters(in: .whitespacesAndNewlines),
            kind: kind,
            dueDate: dueDate,
            status: status
        )
        onSave(item)
        isPresented = false
    }

    private func localized(_ key: String) -> Text {
        Text(LocalizedStringKey(key), bundle: .module)
    }
}
