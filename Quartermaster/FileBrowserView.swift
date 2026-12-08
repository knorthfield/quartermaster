import QuickLook
import SwiftUI

enum ViewMode: String {
    case grid, list
    /// Only for a folder.
    case columns
}

/// The files of the section or the folder that shows, as a grid, a list or columns.
struct FileBrowserView: View {
    @Bindable var model: BrowserModel
    @AppStorage("viewMode") private var viewMode = ViewMode.grid
    @AppStorage("folderViewMode") private var folderViewMode = ViewMode.columns
    @AppStorage("showsPathBar") private var showsPathBar = true
    @AppStorage("cardSize") private var cardSize = 130.0
    @State private var newName = ""

    private var showsFolder: Bool { !model.columns.isEmpty }
    private var mode: ViewMode { showsFolder ? folderViewMode : viewMode }

    var body: some View {
        let items = model.items
        let hasRulesFile = model.columns.last.map { Housekeeper.shared.hasRulesFile(in: $0.folder) } ?? false
        Group {
            if mode == .columns {
                ColumnBrowserView(model: model)
            } else {
                Group {
                    if items.isEmpty {
                        if model.query?.isGathering == true {
                            ProgressView()
                        } else {
                            ContentUnavailableView(showsFolder ? "Empty Folder" : "No Files", systemImage: "tray")
                        }
                    } else if mode == .grid {
                        FileGridView(items: items, selection: $model.selection, cardSize: cardSize, model: model)
                    } else {
                        FileListView(items: items, selection: $model.selection, sortOrder: $model.sortOrder, model: model)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .fileDrop(into: model.columns.last?.folder, model: model, showsTarget: false)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .safeAreaInset(edge: .top, spacing: 0) {
            if let searchQuery = model.searchQuery {
                SearchChipsBar(query: searchQuery, text: model.searchText)
            } else if case .cleanUpRule(let rule) = model.sidebarSelection {
                CleanUpReviewBar(rule: rule, model: model)
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if showsPathBar, let folder = model.columns.last?.folder { PathBar(folder: folder, model: model) }
        }
        .onKeyPress(.space) { model.toggleQuickLook(); return .handled }
        .quickLookPreview($model.quickLookURL, in: items.map(\.url))
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            model.refreshColumns()
        }
        // The rules move files in the folder that shows.
        .onChange(of: Housekeeper.shared.diskRevision) { model.refreshColumns() }
        .inspector(isPresented: Binding(get: { model.showsHousekeeping && showsFolder }, set: { model.showsHousekeeping = $0 })) {
            if let folder = model.columns.last?.folder {
                HousekeepingSidebar(folder: folder, hasRulesFile: hasRulesFile)
                    .inspectorColumnWidth(min: 260, ideal: 300)
            }
        }
        .alert("Rename", isPresented: Binding(
            get: { model.renameTarget != nil }, set: { if !$0 { model.renameTarget = nil } })) {
            TextField("Name", text: $newName)
            Button("Rename") { [target = model.renameTarget] in
                if let target { model.rename(target, to: newName) }
            }
            Button("Cancel", role: .cancel) {}
        }
        .onChange(of: model.renameTarget) { newName = model.renameTarget?.lastPathComponent ?? newName }
        .navigationTitle(model.title)
        .navigationSubtitle(subtitle)
        .toolbar {
            ToolbarItem {
                Picker("View", selection: showsFolder ? $folderViewMode : $viewMode) {
                    Label("Grid", systemImage: "square.grid.2x2").tag(ViewMode.grid)
                    Label("List", systemImage: "list.bullet").tag(ViewMode.list)
                    if showsFolder { Label("Columns", systemImage: "rectangle.split.3x1").tag(ViewMode.columns) }
                }
                .pickerStyle(.segmented)
                // A folder has one more mode. Without a new identity, the toolbar keeps the old width.
                .id(showsFolder)
            }
            ToolbarItem {
                let sources = model.sources
                if !sources.isEmpty {
                    Menu("From", systemImage: model.sourceFilter == nil ? "arrow.down.circle" : "arrow.down.circle.fill") {
                        Button("All Sources") { model.sourceFilter = nil }
                        Divider()
                        ForEach(sources, id: \.name) { source in
                            Toggle("\(source.name) (\(source.count))", isOn: Binding(
                                get: { model.sourceFilter == source.name },
                                set: { model.sourceFilter = $0 ? source.name : nil }))
                        }
                    }
                    .help("Show the files from one download source")
                }
            }
            ToolbarItem {
                Toggle("Housekeeping", image: hasRulesFile ? .doorhangerFill : .doorhanger, isOn: $model.showsHousekeeping)
                .disabled(!showsFolder)
                .help(hasRulesFile ? "This folder has housekeeping rules" : "Show the housekeeping rules of this folder")
            }
            if mode != .columns {
                ToolbarItem {
                    sortMenu
                }
            }
        }
    }

    private var sortMenu: some View {
        Menu("Sort", systemImage: "arrow.up.arrow.down") {
            Button(showsFolder ? "Name" : "Newest First") { model.sortOrder = [] }
            if !showsFolder {
                Button("Name") { model.sortOrder = [KeyPathComparator(\.name, comparator: .localizedStandard)] }
            }
            Button("Size") { model.sortOrder = [KeyPathComparator(\.size, order: .reverse)] }
            Button("Kind") { model.sortOrder = [KeyPathComparator(\.kind)] }
        }
    }

    private var subtitle: String {
        if let count = model.columns.last?.items.count { return count == 1 ? "1 item" : "\(count.formatted()) items" }
        guard let query = model.query, !query.isGathering else { return "" }
        // A search can also find images by their text. They are not in the count of the query.
        let count = max(query.totalCount, model.items.count)
        return query.totalCount > query.itemLimit
            ? "The newest \(query.itemLimit.formatted()) of \(count.fileCount)"
            : count.fileCount
    }
}
