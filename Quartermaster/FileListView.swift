import SwiftUI

struct FileListView: View {
    let items: [FileItem]
    @Binding var selection: Set<URL>
    @Binding var sortOrder: [KeyPathComparator<FileItem>]
    let model: BrowserModel

    var body: some View {
        Table(of: FileItem.self, selection: $selection, sortOrder: $sortOrder) {
            TableColumn("Name", value: \.name) { item in
                HStack {
                    FileThumbnail(url: item.url, size: 20)
                    Text(item.name)
                }
                .draggable(item.url)
            }
            TableColumn("Kind", value: \.kind)
            TableColumn("Size", value: \.size) { item in
                if item.isFolder { Text("--") } else { Text(item.size, format: .byteCount(style: .file)) }
            }
            TableColumn("Date Added", value: \.dateAdded) { item in
                Text(item.dateAdded, format: .dateTime.day().month().year().hour().minute())
            }
        } rows: {
            ForEach(items) { item in
                TableRow(item).dropDestination(for: URL.self) { urls in
                    model.move(urls, droppedOn: item, copy: NSEvent.modifierFlags.contains(.option))
                }
            }
        }
        .contextMenu(forSelectionType: URL.self) { urls in
            FileContextMenu(urls: urls, model: model)
        } primaryAction: { model.open($0) }
    }
}
