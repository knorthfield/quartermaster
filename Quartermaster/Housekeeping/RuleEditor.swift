import SwiftUI

/// The sheet that makes or changes one rule.
struct RuleEditor: View {
    let save: (HousekeepingRule) -> Void
    @Environment(\.dismiss) private var dismiss

    private enum ActionChoice: String, CaseIterable {
        case move = "Move to a folder"
        case trash = "Move to the Trash"
        case tag = "Add a tag"
    }

    @State private var name: String
    @State private var isEnabled: Bool
    @State private var kinds: Set<SearchKind>
    @State private var extensions: String
    @State private var nameContains: String
    @State private var olderThanDays: Int?
    @State private var largerThanMB: Double?
    @State private var source: String
    @State private var action: ActionChoice
    @State private var destination: String
    @State private var tag: String

    private static let tokens = ["{year}", "{month}", "{day}", "{kind}", "{extension}", "{source}"]

    init(rule: HousekeepingRule?, save: @escaping (HousekeepingRule) -> Void) {
        self.save = save
        _name = State(initialValue: rule?.name ?? "")
        _isEnabled = State(initialValue: rule?.enabled ?? true)
        _kinds = State(initialValue: Set(rule?.when.kinds ?? []))
        _extensions = State(initialValue: rule?.when.extensions?.joined(separator: ", ") ?? "")
        _nameContains = State(initialValue: rule?.when.nameContains ?? "")
        _olderThanDays = State(initialValue: rule?.when.olderThanDays)
        _largerThanMB = State(initialValue: rule?.when.largerThanMB)
        _source = State(initialValue: rule?.when.from ?? "")
        switch rule?.then {
        case .moveTo(let path):
            _action = State(initialValue: .move)
            _destination = State(initialValue: path)
            _tag = State(initialValue: "")
        case nil:
            _action = State(initialValue: .move)
            _destination = State(initialValue: "")
            _tag = State(initialValue: "")
        case .trash:
            _action = State(initialValue: .trash)
            _destination = State(initialValue: "")
            _tag = State(initialValue: "")
        case .addTag(let tag):
            _action = State(initialValue: .tag)
            _destination = State(initialValue: "")
            _tag = State(initialValue: tag)
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            Form {
                TextField("Name", text: $name, prompt: Text("File screenshots by month"))
                Section("When a file is") {
                    LabeledContent("Kind") {
                        Menu(kinds.isEmpty ? "Any kind" : SearchKind.allCases.filter(kinds.contains).map(\.title).joined(separator: ", ")) {
                            ForEach(SearchKind.allCases, id: \.self) { kind in
                                Toggle(kind.title, isOn: Binding(
                                    get: { kinds.contains(kind) },
                                    set: { if $0 { kinds.insert(kind) } else { kinds.remove(kind) } }))
                            }
                        }
                        .fixedSize()
                    }
                    TextField("Extension", text: $extensions, prompt: Text("dmg, pkg"))
                    TextField("Name contains", text: $nameContains, prompt: Text("invoice"))
                    TextField("Older than (days)", value: $olderThanDays, format: .number, prompt: Text("30"))
                    TextField("Larger than (MB)", value: $largerThanMB, format: .number, prompt: Text("100"))
                    TextField("Downloaded from", text: $source, prompt: Text("gmail or example.com"))
                }
                Section("Then") {
                    Picker("Action", selection: $action) {
                        ForEach(ActionChoice.allCases, id: \.self) { Text($0.rawValue) }
                    }
                    switch action {
                    case .move:
                        TextField("Folder", text: $destination, prompt: Text("Screenshots/{year}-{month}"))
                        HStack {
                            Text("A name here makes a folder in the same folder as the file.")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            Spacer()
                            Menu("Add Token") {
                                ForEach(Self.tokens, id: \.self) { token in
                                    Button(token) { destination += token }
                                }
                            }
                            .fixedSize()
                            Button("Choose…") { chooseDestination() }
                        }
                    case .tag:
                        TextField("Tag", text: $tag, prompt: Text("Invoices"))
                    case .trash:
                        EmptyView()
                    }
                }
            }
            .formStyle(.grouped)
            HStack {
                if conditions.isEmpty {
                    Text("Set one condition or more.").font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                Button("Cancel", role: .cancel) { dismiss() }
                Button("Save") {
                    if let rule { save(rule) }
                    dismiss()
                }
                .keyboardShortcut(.defaultAction)
                .disabled(rule == nil)
            }
            .padding(16)
        }
        .frame(width: 520, height: 560)
    }

    private var conditions: HousekeepingRule.Conditions {
        let extensionList = extensions.split(whereSeparator: { $0 == "," || $0 == " " })
            .map { $0.lowercased().trimmingCharacters(in: ["."]) }
            .filter { !$0.isEmpty }
        func text(_ value: String) -> String? {
            let trimmed = value.trimmingCharacters(in: .whitespaces)
            return trimmed.isEmpty ? nil : trimmed
        }
        return .init(kinds: kinds.isEmpty ? nil : SearchKind.allCases.filter(kinds.contains),
                     extensions: extensionList.isEmpty ? nil : extensionList,
                     nameContains: text(nameContains), olderThanDays: olderThanDays, largerThanMB: largerThanMB,
                     from: text(source))
    }

    /// `nil` until the rule has a name, a condition and a complete action.
    private var rule: HousekeepingRule? {
        let name = name.trimmingCharacters(in: .whitespaces)
        let conditions = conditions
        guard !name.isEmpty, !conditions.isEmpty else { return nil }
        let then: HousekeepingRule.Action
        switch action {
        case .move:
            let path = destination.trimmingCharacters(in: .whitespaces)
            guard !path.isEmpty else { return nil }
            then = .moveTo(path)
        case .tag:
            let tag = tag.trimmingCharacters(in: .whitespaces)
            guard !tag.isEmpty else { return nil }
            then = .addTag(tag)
        case .trash:
            then = .trash
        }
        return HousekeepingRule(name: name, enabled: isEnabled, when: conditions, then: then)
    }

    private func chooseDestination() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.canCreateDirectories = true
        panel.prompt = "Choose"
        if panel.runModal() == .OK, let url = panel.url {
            destination = NSString(string: url.path).abbreviatingWithTildeInPath
        }
    }
}
