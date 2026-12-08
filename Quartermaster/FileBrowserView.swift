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
    @AppStorage("cardSize") private var cardSize = 130.0

    private var showsFolder: Bool { !model.columns.isEmpty }
    private var mode: ViewMode { showsFolder ? folderViewMode : viewMode }

    var body: some View {
        let items = model.items
        Group {
            if mode == .columns {
                ColumnBrowserView(model: model)
            } else if items.isEmpty {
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
        .safeAreaInset(edge: .top, spacing: 0) {
            if let searchQuery = model.searchQuery {
                SearchChipsBar(query: searchQuery, text: model.searchText)
            } else if case .cleanUpRule(let rule) = model.sidebarSelection {
                CleanUpReviewBar(rule: rule, model: model)
            }
        }
        .onKeyPress(.space) { model.toggleQuickLook(); return .handled }
        .quickLookPreview($model.quickLookURL, in: items.map(\.url))
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            model.refreshColumns()
        }
        .inspector(isPresented: $model.showsInspector) {
            InspectorView(item: model.selectedItems.first)
                .inspectorColumnWidth(min: 240, ideal: 280)
        }
        .navigationTitle(model.title)
        .navigationSubtitle(subtitle)
        .toolbar {
            if showsFolder, mode != .columns {
                ToolbarItem(placement: .navigation) {
                    Button("Enclosing Folder", systemImage: "chevron.left") { model.showEnclosingFolder() }
                        .disabled(!model.canShowEnclosingFolder)
                        .help("Show the folder that contains this folder")
                }
            }
            ToolbarItem {
                Picker("View", selection: showsFolder ? $folderViewMode : $viewMode) {
                    Label("Grid", systemImage: "square.grid.2x2").tag(ViewMode.grid)
                    Label("List", systemImage: "list.bullet").tag(ViewMode.list)
                    if showsFolder { Label("Columns", systemImage: "rectangle.split.3x1").tag(ViewMode.columns) }
                }
                .pickerStyle(.segmented)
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
                Toggle("Inspector", systemImage: "sidebar.trailing", isOn: $model.showsInspector)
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
