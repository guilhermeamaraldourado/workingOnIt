enum TaskStatus: String, Codable, CaseIterable {
    case pending, inProgress, completed

    var next: Self {
        switch self {
        case .pending: .inProgress
        case .inProgress: .completed
        case .completed: .pending
        }
    }
}
