import Foundation
import SwiftData

@MainActor
enum TaskStore {
    static let container: ModelContainer = {
        do {
            return try ModelContainer(for: TaskList.self, TaskItem.self,
                                      configurations: ModelConfiguration(cloudKitDatabase: .none))
        } catch {
            fatalError("Could not open the local task database: \(error)")
        }
    }()

    enum CaptureError: LocalizedError {
        case emptyTitle
        var errorDescription: String? { String(localized: "Enter a task name.") }
    }

    @discardableResult
    static func add(_ text: String, to list: TaskList? = nil, in context: ModelContext) throws -> TaskItem {
        let title = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty else { throw CaptureError.emptyTitle }
        let destination = try list ?? inbox(in: context)
        let item = TaskItem(title: title, list: destination)
        context.insert(item)
        try context.save()
        return item
    }

    private static func inbox(in context: ModelContext) throws -> TaskList {
        var query = FetchDescriptor<TaskList>(predicate: #Predicate { $0.isInbox })
        query.fetchLimit = 1
        if let existing = try context.fetch(query).first { return existing }
        let inbox = TaskList(title: String(localized: "Inbox"), isInbox: true)
        context.insert(inbox)
        return inbox
    }
}
