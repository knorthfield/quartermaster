import SwiftUI

/// The folders that have rules, and the record of what the rules did.
/// The rules of a folder are edited in the sidebar of that folder.
struct HousekeepingView: View {
    let model: BrowserModel
    var housekeeper = Housekeeper.shared

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Housekeeping").font(.title2.bold())
                    Text("Rules that tidy a folder for you. To add or change rules, open the folder and click the Housekeeping button in the toolbar. The rules of a folder are in the hidden file \(HousekeepingRules.fileName) in that folder. Files move or go to the Trash. Nothing is deleted.")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if housekeeper.folders.isEmpty {
                    ContentUnavailableView {
                        Label("No Folders", image: "doorhanger")
                    } description: {
                        Text("Open a folder, such as Downloads, and click the Housekeeping button in the toolbar.")
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 30)
                }
                ForEach(housekeeper.folders) { folder in
                    FolderRow(folder: folder, housekeeper: housekeeper) {
                        model.sidebarSelection = .folder(folder.url)
                        model.showsHousekeeping = true
                    }
                }
                if !housekeeper.log.entries.isEmpty {
                    ActivityList(housekeeper: housekeeper)
                }
            }
            .padding(20)
        }
        .navigationTitle("Housekeeping")
    }
}

private struct FolderRow: View {
    let folder: Housekeeper.Folder
    let housekeeper: Housekeeper
    let showRules: () -> Void

    var body: some View {
        HStack {
            Button(action: showRules) {
                HStack {
                    Image(systemName: "folder.fill").foregroundStyle(.tint)
                    VStack(alignment: .leading) {
                        Text(folder.url.lastPathComponent).font(.headline)
                        Text(folder.url.path(percentEncoded: false)).font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer()
                    Text(statusText).foregroundStyle(.secondary)
                }
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .help("Show the folder and its rules")
            Toggle("On", isOn: Binding(get: { !folder.isPaused }, set: { housekeeper.setPaused(!$0, for: folder) }))
                .toggleStyle(.switch)
                .labelsHidden()
                .help(folder.isPaused ? "The rules of this folder are paused" : "The rules of this folder run automatically")
        }
        .padding(14)
        .background(.quaternary.opacity(0.5), in: .rect(cornerRadius: 12))
    }

    private var statusText: String {
        switch housekeeper.status(of: folder) {
        case .active(let rules): rules.rules.count == 1 ? "1 rule" : "\(rules.rules.count) rules"
        case .paused: "Paused"
        case .needsReview: "Needs approval"
        case .invalid: "Error in the rules file"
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
