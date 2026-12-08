import QuickLook
import SwiftUI

enum ViewMode: String {
    case grid, list
}

/// The files of the section that shows, as a grid or a list.
struct FileBrowserView: View {
    @Bindable var model: BrowserModel
    @AppStorage("viewMode") private var viewMode = ViewMode.grid
    @AppStorage("cardSize") private var cardSize = 130.0

    var body: some View {
        let items = model.items
        Group {
            if items.isEmpty {
                if model.query?.isGathering == true {
                    ProgressView()
                } else {
                    ContentUnavailableView("No Files", systemImage: "tray")
                }
            } else if viewMode == .grid {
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
        .inspector(isPresented: $model.showsInspector) {
            InspectorView(item: model.selectedItems.first)
                .inspectorColumnWidth(min: 240, ideal: 280)
        }
        .navigationTitle(model.title)
        .navigationSubtitle(subtitle)
        .toolbar {
            ToolbarItem {
                Picker("View", selection: $viewMode) {
                    Label("Grid", systemImage: "square.grid.2x2").tag(ViewMode.grid)
                    Label("List", systemImage: "list.bullet").tag(ViewMode.list)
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
            ToolbarItem {
                Menu("Sort", systemImage: "arrow.up.arrow.down") {
                    Button("Newest First") { model.sortOrder = [] }
                    Button("Name") { model.sortOrder = [KeyPathComparator(\.name, comparator: .localizedStandard)] }
                    Button("Size") { model.sortOrder = [KeyPathComparator(\.size, order: .reverse)] }
                    Button("Kind") { model.sortOrder = [KeyPathComparator(\.kind)] }
                }
            }
        }
    }

    private var subtitle: String {
        guard let query = model.query, !query.isGathering else { return "" }
        // A search can also find images by their text. They are not in the count of the query.
        let count = max(query.totalCount, model.items.count)
        return query.totalCount > query.itemLimit
            ? "The newest \(query.itemLimit.formatted()) of \(count.fileCount)"
            : count.fileCount
    }
}
