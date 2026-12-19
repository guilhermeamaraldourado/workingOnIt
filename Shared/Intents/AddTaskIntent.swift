import AppIntents
import SwiftData

struct AddTaskIntent: AppIntent {
    static let title: LocalizedStringResource = "Add a task to Inbox"

    @Parameter(title: "Task")
    var task: String

    @MainActor
    func perform() async throws -> some IntentResult {
        try TaskStore.add(task, in: ModelContext(TaskStore.container))
        return .result()
    }
}

struct TaskShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: AddTaskIntent(),
                    phrases: ["Add a task in \(.applicationName)"],
                    shortTitle: "Add task", systemImageName: "plus.circle")
    }
}
