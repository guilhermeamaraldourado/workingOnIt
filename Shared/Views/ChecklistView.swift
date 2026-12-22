import SwiftUI
import SwiftData
#if os(iOS)
import UIKit
#endif

struct ChecklistView: View {
    let list: TaskList?
    @Environment(\.modelContext) private var context
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private enum Field: Hashable {
        case task(TaskItem)
        case draft
    }

    @FocusState private var focusedField: Field?
    @State private var focusDraftRequested = false
    // Freeze the visible order while editing, including the position of the input row.
    @State private var editingRows: [Field]?
    @State private var draft = ""
    @State private var searchText = ""
    @State private var errorMessage: String?
    #if os(iOS)
    @State private var keyboardVisible = false
    #endif

    private var rows: [Field] {
        if let editingRows { return editingRows }
        let items = list?.orderedItems ?? []
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return items.map(Field.task) + [.draft] }
        return items.filter { $0.title.localizedStandardContains(query) }.map(Field.task)
    }

    var body: some View {
        ScrollViewReader { proxy in
            checklist
                .searchable(text: $searchText, placement: .toolbar, prompt: "Search tasks")
                #if os(iOS) || os(visionOS)
                .searchToolbarBehavior(.minimize)
                #endif
                .onChange(of: searchText) { _, _ in
                    if editingRows != nil { finishEditing() }
                }
                .scrollIndicators(.hidden)
                .onChange(of: focusDraftRequested) { _, requested in
                    if requested { proxy.scrollTo(Field.draft) }
                }
                .onChange(of: editingRows?.firstIndex(of: .draft)) { _, _ in
                    if focusedField == .draft {
                        proxy.scrollTo(Field.draft)
                    }
                }
                #if os(iOS)
                .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardDidShowNotification)) { _ in
                    if let focusedField { proxy.scrollTo(focusedField) }
                }
                #endif
        }
    }

    private var checklist: some View {
        let displayedRows = rows
        return List {
            if displayedRows.isEmpty {
                Label("No matching tasks", systemImage: "magnifyingglass")
                    .foregroundStyle(.secondary)
                    .listRowBackground(Color.clear)
            }
            ForEach(displayedRows, id: \.self) { field in
                switch field {
                case .task(let item): taskRow(item)
                case .draft: draftRow
                }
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
        .onChange(of: focusedField) { _, field in
            if field != nil {
                if editingRows == nil { editingRows = displayedRows }
            } else {
                #if os(macOS)
                // Return can briefly clear focus before the new row appears.
                guard !focusDraftRequested else { return }
                #endif
                #if os(iOS)
                guard !keyboardVisible else { return }
                #endif
                finishEditing()
            }
        }
        #if os(iOS)
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillShowNotification)) { _ in
            keyboardVisible = true
        }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardDidHideNotification)) { _ in
            keyboardVisible = false
            finishEditing()
        }
        #endif
        .toolbar {
            #if os(iOS) || os(visionOS)
            DefaultToolbarItem(kind: .search, placement: .topBarTrailing)
            #endif
            if let list {
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.35)) {
                            finishEditing()
                            guard editingRows == nil else { return }
                            list.sortAlphabetically.toggle()
                        }
                    } label: {
                        if list.sortAlphabetically {
                            Label("Sort by creation date", systemImage: "calendar")
                        } else {
                            Text("A–Z").accessibilityLabel("Sort alphabetically")
                        }
                    }
                    .labelStyle(.iconOnly)
                }
            }
            #if os(iOS)
            ToolbarItemGroup(placement: .keyboard) {
                if focusedField != nil {
                    Spacer()
                    Button("OK", systemImage: "checkmark.circle.fill") {
                        saveDraft()
                        if errorMessage == nil { focusedField = nil }
                    }
                }
            }
            #endif
        }
    }

    private func taskRow(_ task: TaskItem) -> some View {
        @Bindable var item = task
        return HStack(alignment: .top, spacing: 4) {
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
                .focused($focusedField, equals: .task(item))
                #if os(macOS)
                .onKeyPress(.return) {
                    startDraft(after: item)
                    return .handled
                }
                #endif
                // Keep Return as a newline on iOS so the field stays focused.
                #if !os(iOS)
                .onSubmit { startDraft(after: item) }
                #endif
                .onChange(of: item.title) { old, new in
                    if new.isEmpty {
                        deleteTask(item)
                        return
                    }
                    guard isReturn(old, new) else { return }
                    item.title = old
                    startDraft(after: item)
                }
                .foregroundStyle(item.status == .completed ? .secondary : .primary)
        }
        .listRowInsets(EdgeInsets(
            top: 4, leading: 12, bottom: 4, trailing: 12)
        )
        .listRowBackground(Color.clear)
        #if !os(watchOS)
        .listRowSeparator(.hidden)
        #endif
    }

    // Vertical text fields can insert a newline instead of invoking onSubmit.
    private func isReturn(_ old: String, _ new: String) -> Bool {
        new.contains("\n") && new.replacingOccurrences(of: "\n", with: "") == old
    }

    private var draftRow: some View {
        TextField("New task", text: $draft, axis: .vertical)
            .focused($focusedField, equals: .draft)
            .task(id: focusDraftRequested) {
                guard focusDraftRequested else { return }
                // Wait for the list to place the draft before transferring focus.
                await Task.yield()
                guard !Task.isCancelled, focusDraftRequested else { return }
                focusedField = .draft
                focusDraftRequested = false
            }
            #if os(macOS)
            .onKeyPress(.return) {
                submitDraft()
                return .handled
            }
            #endif
            #if !os(iOS)
            .onSubmit { submitDraft() }
            #endif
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
        var fields = rows.filter { $0 != .draft }
        guard let index = fields.firstIndex(of: .task(item)) else { return }
        fields.insert(.draft, at: index + 1)
        editingRows = fields
        focusDraftRequested = true
    }

    private func deleteTask(_ item: TaskItem) {
        var fields = rows
        guard let index = fields.firstIndex(of: .task(item)) else { return }
        if index > 0 {
            focusedField = fields[index - 1]
        } else {
            fields.removeAll { $0 == .draft }
            fields.insert(.draft, at: 0)
            editingRows = fields
            focusedField = .draft
        }

        // Let the cursor settle on the previous row before closing the gap.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.18) {
            guard !item.isDeleted, item.title.isEmpty else { return }
            withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.25)) {
                removeTask(item)
            }
        }
    }

    private func removeTask(_ item: TaskItem) {
        context.delete(item)
        do {
            try context.save()
            editingRows?.removeAll { $0 == .task(item) }
            errorMessage = nil
        } catch {
            context.rollback()
            errorMessage = error.localizedDescription
        }
    }

    private func submitDraft() {
        saveDraft()
        #if os(macOS)
        focusDraftRequested = true
        #elseif !os(iOS)
        DispatchQueue.main.async { focusedField = .draft }
        #endif
    }

    private func finishEditing() {
        focusDraftRequested = false
        guard editingRows != nil else { return }
        if !draft.isEmpty { saveDraft() }
        guard errorMessage == nil else { return }
        focusedField = nil
        editingRows = nil
    }

    private func saveDraft() {
        let title = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        errorMessage = nil
        do {
            if !title.isEmpty {
                let item = try TaskStore.add(title, to: list, in: context)
                if let index = editingRows?.firstIndex(of: .draft) {
                    editingRows?.insert(.task(item), at: index)
                }
            }
            draft = ""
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
