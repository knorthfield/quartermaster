import QuickLook
import SwiftUI

/// The folder of the sidebar as columns: each selected folder opens as the next column, and a
/// selected file shows its preview after the last column.
struct ColumnBrowserView: View {
    @Bindable var model: BrowserModel
    @FocusState private var focusedColumn: Int?
    private static let end = "end"

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal) {
                HStack(spacing: 0) {
                    ForEach(Array(model.columns.enumerated()), id: \.element.folder) { index, column in
                        FolderColumnView(column: column, index: index, model: model, focusedColumn: $focusedColumn)
                        Divider()
                    }
                    if let item = previewItem {
                        InspectorView(item: item).frame(width: 300)
                    }
                    Color.clear.frame(width: 0).id(Self.end)
                }
            }
            .onChange(of: model.selection) { proxy.scrollTo(Self.end, anchor: .trailing) }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .onKeyPress(.space) { model.toggleQuickLook(); return .handled }
        .quickLookPreview($model.quickLookURL, in: model.items.map(\.url))
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            model.refreshColumns()
        }
        .navigationTitle(model.title)
        .navigationSubtitle(subtitle)
    }

    /// The one selected item, if it is not a folder.
    private var previewItem: FileItem? {
        let selected = model.selectedItems
        return selected.count == 1 && !selected[0].isFolder ? selected[0] : nil
    }

    private var subtitle: String {
        guard let count = model.columns.last?.items.count else { return "" }
        return count == 1 ? "1 item" : "\(count.formatted()) items"
    }
}

/// One folder of the column view.
private struct FolderColumnView: View {
    let column: FolderColumn
    let index: Int
    let model: BrowserModel
    var focusedColumn: FocusState<Int?>.Binding

    var body: some View {
        List(column.items, selection: Binding(
            get: { model.selection(inColumn: index) },
            set: { model.select($0, inColumn: index) })) { item in
            HStack(spacing: 6) {
                FileThumbnail(url: item.url, size: 16)
                Text(item.name).lineLimit(1).truncationMode(.middle)
                Spacer(minLength: 0)
                if item.isFolder {
                    Image(systemName: "chevron.right").font(.caption2).foregroundStyle(.tertiary)
                }
            }
            .draggable(item.url)
            .listRowSeparator(.hidden)
        }
        .contextMenu(forSelectionType: URL.self) { urls in
            FileContextMenu(urls: urls, model: model)
        } primaryAction: { urls in
            model.open(urls.filter { url in column.items.contains { $0.url == url && !$0.isFolder } })
        }
        .overlay {
            if column.items.isEmpty { Text("Empty Folder").foregroundStyle(.secondary) }
        }
        .frame(width: 220)
        .focused(focusedColumn, equals: index)
        .onKeyPress(.rightArrow) {
            guard index + 1 < model.columns.count, let first = model.columns[index + 1].items.first else { return .ignored }
            model.select([first.url], inColumn: index + 1)
            focusedColumn.wrappedValue = index + 1
            return .handled
        }
        .onKeyPress(.leftArrow) {
            guard index > 0 else { return .ignored }
            model.select([column.folder], inColumn: index - 1)
            focusedColumn.wrappedValue = index - 1
            return .handled
        }
    }
}
