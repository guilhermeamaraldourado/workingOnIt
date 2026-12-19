import SwiftUI
import SwiftData

struct ContentView: View {
    @Query(sort: \TaskList.createdAt) private var lists: [TaskList]
    @State private var selection: TaskList?

    var body: some View {
        NavigationSplitView {
            List(lists, selection: $selection) { list in
                NavigationLink(value: list) {
                    Label(list.title, systemImage: list.isInbox ? "tray" : "checklist")
                }
            }
            .overlay {
                if lists.isEmpty {
                    ContentUnavailableView("Working on It", systemImage: "checklist",
                                           description: Text("Create your first list."))
                }
            }
            .navigationTitle("Working on It")
            .toolbar { NewListButton(selection: $selection) }
        } detail: {
            if let selection {
                ChecklistView(list: selection).id(selection.persistentModelID)
            } else {
                ContentUnavailableView("Select a list", systemImage: "checklist")
            }
        }
    }
}

#Preview {
    ContentView().modelContainer(for: TaskList.self, inMemory: true)
}
