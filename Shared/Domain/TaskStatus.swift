enum TaskStatus: String, Codable, CaseIterable {
    case pending, inProgress, completed

    var sortOrder: Int {
        switch self {
        case .inProgress: 0
        case .pending: 1
        case .completed: 2
        }
    }

    var next: Self {
        switch self {
        case .pending: .inProgress
        case .inProgress: .completed
        case .completed: .pending
        }
    }
}
