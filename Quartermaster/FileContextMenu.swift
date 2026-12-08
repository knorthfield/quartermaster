import SwiftUI

/// The right-click menu for one or more files.
struct FileContextMenu: View {
    let urls: Set<URL>
    let model: BrowserModel
    @Environment(Pins.self) private var pins

    var body: some View {
        Button("Quick Look") {
            model.selection = urls
            model.quickLookURL = model.items.first { urls.contains($0.id) }?.url
        }
        Button("Open") { model.open(urls) }
        Button("Show in Finder") { model.showInFinder(urls) }
        if let url = urls.first, urls.count == 1 {
            Button("Rename…") { model.renameTarget = url }
            Button("Pin Folder to Sidebar") { pins.pinFolder(of: url) }
        }
        Divider()
        Button("Copy") { model.copy(urls) }
        Button("Copy Path") { model.copyPaths(of: urls) }
        Button("Copy Text in Image or PDF") { model.copyText(in: urls) }
        Divider()
        Button("Move to Trash", role: .destructive) { model.moveToTrash(urls) }
    }
}
