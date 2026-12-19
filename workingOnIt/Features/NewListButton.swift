import SwiftUI
import SwiftData

struct NewListButton: View {
    @Binding var selection: TaskList?
    @Environment(\.modelContext) private var context
    @State private var presenting = false
    @State private var title = ""

    var body: some View {
        Button("New list", systemImage: "plus") {
            title = ""
            presenting = true
        }
        .alert("New list", isPresented: $presenting) {
            TextField("Name", text: $title)
            Button("Create") {
                let list = TaskList(title: title.trimmingCharacters(in: .whitespacesAndNewlines))
                context.insert(list)
                selection = list
            }
            .disabled(title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            Button("Cancel", role: .cancel) {}
        }
    }
}
