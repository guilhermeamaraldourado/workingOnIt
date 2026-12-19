import SwiftUI
import SwiftData

struct ChecklistView: View {
    let list: TaskList?
    @Environment(\.modelContext) private var context
    @State private var draft = ""
    @State private var errorMessage: String?

    var body: some View {
        List {
            ForEach(list?.orderedItems ?? []) { item in
                HStack {
                    Button {
                        withAnimation { item.advance() }
                    } label: {
                        Image(systemName: item.status.symbol)
                            .frame(minWidth: 32, minHeight: 32)
                    }
                    .buttonStyle(.borderless)
                    .accessibilityLabel(item.status.label)
                    .accessibilityHint(item.status.next.label)
                    Text(item.title)
                        .foregroundStyle(item.status == .completed ? .secondary : .primary)
                }
            }
            HStack {
                TextField("New task", text: $draft).onSubmit(add)
                Button("Add", systemImage: "plus.circle.fill", action: add)
                    .labelStyle(.iconOnly)
                    .buttonStyle(.borderless)
                    .disabled(draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
            if let errorMessage { Text(errorMessage).foregroundStyle(.red) }
        }
        .navigationTitle(list?.title ?? String(localized: "Inbox"))
    }

    private func add() {
        guard !draft.isEmpty else { return }
        do {
            try TaskStore.add(draft, to: list, in: context)
            draft = ""
            errorMessage = nil
        } catch {
            context.rollback()
            errorMessage = error.localizedDescription
        }
    }
}

private extension TaskStatus {
    var symbol: String {
        switch self {
        case .pending: "circle"
        case .inProgress: "circle.lefthalf.filled"
        case .completed: "checkmark.circle.fill"
        }
    }

    var label: LocalizedStringKey {
        switch self {
        case .pending: "Pending"
        case .inProgress: "In progress"
        case .completed: "Completed"
        }
    }
}
