import SwiftUI

/// The folders with rules, their rules, and the record of what the rules did.
struct HousekeepingView: View {
    var housekeeper = Housekeeper.shared
    @State private var errorMessage: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Housekeeping").font(.title2.bold())
                        Text("Rules that tidy a folder for you. The rules of a folder are in the hidden file \(HousekeepingRules.fileName) in that folder. Files move or go to the Trash. Nothing is deleted.")
                            .font(.callout)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer()
                    Button("Add Folder…", systemImage: "plus") { chooseFolder() }
                }
                if housekeeper.folders.isEmpty {
                    ContentUnavailableView("No Folders", systemImage: "wand.and.sparkles",
                                           description: Text("Add a folder, such as Downloads, then give it rules."))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 30)
                }
                ForEach(housekeeper.folders) { folder in
                    FolderRulesCard(folder: folder, housekeeper: housekeeper)
                }
                if !housekeeper.log.entries.isEmpty {
                    ActivityList(housekeeper: housekeeper)
                }
            }
            .padding(20)
        }
        .navigationTitle("Housekeeping")
        .alert("Quartermaster cannot add the folder", isPresented: Binding(get: { errorMessage != nil }, set: { _ in errorMessage = nil })) {
        } message: {
            Text(errorMessage ?? "")
        }
    }

    private func chooseFolder() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.prompt = "Add"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do { try housekeeper.add(url) } catch { errorMessage = error.localizedDescription }
    }
}

private struct FolderRulesCard: View {
    let folder: Housekeeper.Folder
    let housekeeper: Housekeeper
    /// The index of the rule in the editor. -1: a new rule. `nil`: the editor is closed.
    @State private var editedIndex: Int?
    @State private var preview: HousekeepingPlan?

    var body: some View {
        let status = housekeeper.status(of: folder)
        let canEdit = if case .active = status { true } else if case .paused = status { true } else { false }
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Image(systemName: "folder.fill").foregroundStyle(.tint)
                VStack(alignment: .leading) {
                    Text(folder.url.lastPathComponent).font(.headline)
                    Text(folder.url.path(percentEncoded: false)).font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                Toggle("On", isOn: Binding(get: { !folder.isPaused }, set: { housekeeper.setPaused(!$0, for: folder) }))
                    .toggleStyle(.switch)
                    .labelsHidden()
                    .help(folder.isPaused ? "The rules of this folder are paused" : "The rules of this folder run automatically")
                Menu("More", systemImage: "ellipsis.circle") {
                    Button("Show the Rules File in Finder") {
                        NSWorkspace.shared.activateFileViewerSelecting([HousekeepingRules.fileURL(in: folder.url)])
                    }
                    Button("Remove Folder", role: .destructive) { housekeeper.remove(folder) }
                }
                .labelStyle(.iconOnly)
                .menuIndicator(.hidden)
                .fixedSize()
            }
            switch status {
            case .invalid(let message):
                Label("The rules file has an error. \(message)", systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(.red)
            case .needsReview:
                HStack {
                    Label("The rules file changed outside Quartermaster. The rules do not run. Read them, then approve them.",
                          systemImage: "exclamationmark.shield.fill")
                        .foregroundStyle(.orange)
                    Spacer()
                    Button("Approve Rules") { housekeeper.approve(folder) }
                }
            case .active, .paused:
                EmptyView()
            }
            if let rules = status.rules {
                if rules.rules.isEmpty {
                    Text("No rules.").foregroundStyle(.secondary)
                }
                ForEach(Array(rules.rules.enumerated()), id: \.offset) { index, rule in
                    RuleRow(rule: rule, canEdit: canEdit,
                            setEnabled: { isEnabled in save(rules) { $0.rules[index].enabled = isEnabled } },
                            edit: { editedIndex = index },
                            move: { offset in save(rules) { $0.rules.swapAt(index, index + offset) } },
                            canMoveUp: index > 0, canMoveDown: index < rules.rules.count - 1,
                            delete: { save(rules) { $0.rules.remove(at: index) } })
                }
                HStack {
                    Button("Add Rule", systemImage: "plus") { editedIndex = -1 }
                        .disabled(!canEdit)
                    Spacer()
                    Button("Preview") { preview = housekeeper.preview(folder) }
                    Button("Run Now") { housekeeper.run(folder) }
                        .disabled(status != .active(rules))
                }
                .sheet(isPresented: Binding(get: { editedIndex != nil }, set: { if !$0 { editedIndex = nil } })) {
                    let index = editedIndex ?? -1
                    RuleEditor(rule: rules.rules.indices.contains(index) ? rules.rules[index] : nil) { rule in
                        save(rules) {
                            if $0.rules.indices.contains(index) { $0.rules[index] = rule } else { $0.rules.append(rule) }
                        }
                    }
                }
            }
        }
        .padding(14)
        .background(.quaternary.opacity(0.5), in: .rect(cornerRadius: 12))
        .sheet(isPresented: Binding(get: { preview != nil }, set: { if !$0 { preview = nil } })) {
            if let preview { PreviewSheet(plan: preview, folder: folder.url) }
        }
    }

    /// Changes a copy of the rules and writes it to the rules file.
    private func save(_ rules: HousekeepingRules, _ change: (inout HousekeepingRules) -> Void) {
        var changed = rules
        change(&changed)
        try? housekeeper.save(changed, for: folder)
    }
}

private struct RuleRow: View {
    let rule: HousekeepingRule
    let canEdit: Bool
    let setEnabled: (Bool) -> Void
    let edit: () -> Void
    let move: (Int) -> Void
    let canMoveUp: Bool
    let canMoveDown: Bool
    let delete: () -> Void

    var body: some View {
        HStack {
            Toggle("On", isOn: Binding(get: { rule.enabled }, set: setEnabled))
                .labelsHidden()
            VStack(alignment: .leading, spacing: 1) {
                Text(rule.name)
                Text(rule.summary).font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            Menu("Rule", systemImage: "ellipsis") {
                Button("Edit…", action: edit)
                Button("Move Up") { move(-1) }.disabled(!canMoveUp)
                Button("Move Down") { move(1) }.disabled(!canMoveDown)
                Divider()
                Button("Delete", role: .destructive, action: delete)
            }
            .labelStyle(.iconOnly)
            .menuIndicator(.hidden)
            .fixedSize()
        }
        .disabled(!canEdit)
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(.background, in: .rect(cornerRadius: 8))
    }
}

private struct PreviewSheet: View {
    let plan: HousekeepingPlan
    let folder: URL
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Preview").font(.title3.bold())
            Text(plan.actions.isEmpty ? "A run has nothing to do now." : "A run does this now. The preview changed nothing.")
                .foregroundStyle(.secondary)
            List(plan.actions) { action in
                VStack(alignment: .leading) {
                    Text(action.file.lastPathComponent)
                    Text("\(description(of: action.kind)) · rule “\(action.ruleName)”")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            HStack {
                Spacer()
                Button("Done") { dismiss() }.keyboardShortcut(.defaultAction)
            }
        }
        .padding(20)
        .frame(width: 480, height: 380)
    }

    private func description(of kind: PlannedAction.Kind) -> String {
        switch kind {
        case .move(let destination):
            let path = destination.path(percentEncoded: false)
            let base = folder.path(percentEncoded: false)
            return "Move to " + (path.hasPrefix(base) ? String(path.dropFirst(base.count)) : path)
        case .trash: return "Move to Trash"
        case .addTag(let tag): return "Add the tag “\(tag)”"
        }
    }
}

private struct ActivityList: View {
    let housekeeper: Housekeeper
    private static let shownEntries = 30

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Activity").font(.title3.bold())
            ForEach(housekeeper.log.entries.prefix(Self.shownEntries)) { entry in
                HStack {
                    Image(systemName: symbol(for: entry.action)).foregroundStyle(.secondary).frame(width: 20)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(text(for: entry)).strikethrough(entry.isUndone)
                        Text("Rule “\(entry.ruleName)” · \(entry.date.formatted(.relative(presentation: .named)))")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    if housekeeper.log.canUndo(entry) {
                        Button("Undo") { try? housekeeper.undo(entry) }
                            .help("Puts the file back and pauses the rules of its folder")
                    }
                }
            }
        }
    }

    private func symbol(for action: HousekeepingLog.Entry.Action) -> String {
        switch action {
        case .moved: "arrow.right.circle"
        case .trashed: "trash"
        case .tagged: "tag"
        }
    }

    private func text(for entry: HousekeepingLog.Entry) -> String {
        let name = entry.from.lastPathComponent
        switch entry.action {
        case .moved: return "Moved \(name) to \(entry.to?.deletingLastPathComponent().lastPathComponent ?? "")"
        case .trashed: return "Moved \(name) to the Trash"
        case .tagged: return "Added the tag “\(entry.tag ?? "")” to \(name)"
        }
    }
}
