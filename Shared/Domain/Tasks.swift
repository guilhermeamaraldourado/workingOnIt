import Foundation
import SwiftData

@Model
final class TaskList {
    var title = ""
    var createdAt = Date()
    var isInbox = false
    var sortAlphabetically = false
    @Relationship(deleteRule: .cascade, inverse: \TaskItem.list)
    var items: [TaskItem]? = []

    init(title: String, isInbox: Bool = false) {
        self.title = title
        self.isInbox = isInbox
    }

    var orderedItems: [TaskItem] {
        (items ?? []).sorted {
            if $0.status != $1.status {
                return $0.status.sortOrder < $1.status.sortOrder
            }
            if sortAlphabetically {
                let order = $0.title.localizedStandardCompare($1.title)
                if order != .orderedSame { return order == .orderedAscending }
            }
            return $0.createdAt < $1.createdAt
        }
    }
}

@Model
final class TaskItem {
    var title = ""
    var createdAt = Date()
    var status = TaskStatus.pending
    var list: TaskList?

    init(title: String, list: TaskList) {
        self.title = title
        self.list = list
    }

    func advance() {
        status = status.next
    }
}
