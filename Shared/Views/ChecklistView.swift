import SwiftUI
import SwiftData
#if os(iOS)
import UIKit
#endif

struct ChecklistView: View {
    let list: TaskList?
    @Environment(\.modelContext) private var context
    private enum Field: Hashable {
        case task(PersistentIdentifier)
        case draft
    }

    @FocusState private var focusedField: Field?
    @State private var draftAfter: PersistentIdentifier?
    @State private var draft = ""
    @State private var errorMessage: String?
    #if os(iOS)
    @State private var keyboardVisible = false
    #endif

    var body: some View {
        let items = list?.orderedItems ?? []
        List {
            ForEach(items) { item in
                @Bindable var item = item
                HStack(alignment: .top, spacing: 4) {
                    Button {
                        withAnimation { item.advance() }
                    } label: {
                        Image(systemName: item.status.symbol)
                            .font(.system(size: 20, weight: .light))
                            .frame(minWidth: 24, minHeight: 24, alignment: .top)
                    }
                    .buttonStyle(.borderless)
                    .accessibilityLabel(item.status.label)
                    .accessibilityHint(item.status.next.label)
                    TextField("Task", text: $item.title, axis: .vertical)
                        .focused($focusedField, equals: .task(item.persistentModelID))
                        .submitLabel(.next)
                        .onSubmit { startDraft(after: item) }
                        .onChange(of: item.title) { old, new in
                            guard isReturn(old, new) else { return }
                            item.title = old
                            startDraft(after: item)
                        }
                        .foregroundStyle(item.status == .completed ? .secondary : .primary)
                }
                .listRowInsets(EdgeInsets(
                    top: 8, leading: 12, bottom: 8, trailing: 12)
                )
                .listRowBackground(Color.clear)
                #if !os(watchOS)
                //.listRowSeparator(.hidden)
                #endif
                if draftAfter == item.persistentModelID {
                    draftRow
                }
            }
            if draftAfter == nil {
                draftRow
            }
            if let errorMessage {
                Text(errorMessage).foregroundStyle(.red)
                    .listRowBackground(Color.clear)
            }
        }
        .scrollContentBackground(.hidden)
        .textFieldStyle(.plain)
        .environment(\.defaultMinListRowHeight, 32)
        .navigationTitle(list?.title ?? String(localized: "Inbox"))
        .padding(12)
        #if os(iOS)
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillShowNotification)) { _ in
            keyboardVisible = true
        }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardDidHideNotification)) { _ in
            keyboardVisible = false
            if focusedField == nil || !draft.isEmpty { saveDraft() }
        }
        .toolbar {
            if keyboardVisible && focusedField != nil {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("OK", systemImage: "checkmark.circle.fill") {
                        saveDraft()
                        if errorMessage == nil { focusedField = nil }
                    }
                }
            }
        }
        #endif
    }

    // Vertical text fields can insert a newline instead of invoking onSubmit.
    private func isReturn(_ old: String, _ new: String) -> Bool {
        new.contains("\n") && new.replacingOccurrences(of: "\n", with: "") == old
    }

    private var draftRow: some View {
        TextField("New task", text: $draft, axis: .vertical)
            .focused($focusedField, equals: .draft)
            .submitLabel(.next)
            .onSubmit { submitDraft() }
            .onChange(of: draft) { old, new in
                guard isReturn(old, new) else { return }
                draft = old
                submitDraft()
            }
            .listRowBackground(Color.clear)
            #if !os(watchOS)
            .listRowSeparator(.hidden)
            #endif
    }

    private func startDraft(after item: TaskItem) {
        saveDraft()
        guard errorMessage == nil else { return }
        draftAfter = item.persistentModelID
        DispatchQueue.main.async { focusedField = .draft }
    }

    private func submitDraft() {
        saveDraft()
        DispatchQueue.main.async { focusedField = .draft }
    }

    private func saveDraft() {
        let title = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        errorMessage = nil
        do {
            if !title.isEmpty {
                try TaskStore.add(title, to: list, in: context)
            }
            draft = ""
            draftAfter = nil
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

#Preview {
    let list = TaskList(title: "Personal")

    let first = TaskItem(title: "Buy groceries and many other good things for the body", list: list)
    let second = TaskItem(title: "Study SwiftUI", list: list)
    let third = TaskItem(title: "Go to the gym", list: list)

    second.status = .inProgress
    third.status = .completed

    list.items = [first, second, third]

    return NavigationStack {
        ChecklistView(list: list)
    }
    .modelContainer(for: TaskList.self, inMemory: true)
}
