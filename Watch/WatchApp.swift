import SwiftUI
import SwiftData

@main
struct WatchApp: App {
    var body: some Scene {
        WindowGroup {
            WatchInbox()
        }
        .modelContainer(TaskStore.container)
    }
}

private struct WatchInbox: View {
    @Query(filter: #Predicate<TaskList> { $0.isInbox }) private var inboxes: [TaskList]

    var body: some View {
        NavigationStack {
            ChecklistView(list: inboxes.first)
        }
    }
}
