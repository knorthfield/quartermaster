import SwiftUI

struct SidebarView: View {
    @Bindable var model: BrowserModel
    @Environment(Pins.self) private var pins

    var body: some View {
        List(selection: $model.sidebarSelection) {
            Section("Folders") {
                ForEach(Self.folders, id: \.url) { folder in
                    Label(FileManager.default.displayName(atPath: folder.url.path), systemImage: folder.systemImage)
                        .tag(SidebarSelection.folder(folder.url))
                        .fileDrop(into: folder.url, model: model)
                }
                ForEach(pins.folders.filter { pin in !Self.folders.contains { $0.url.path == pin.path } }, id: \.self) { folder in
                    Label(folder.lastPathComponent, systemImage: "folder")
                        .tag(SidebarSelection.folder(folder))
                        .fileDrop(into: folder, model: model)
                        .contextMenu { Button("Unpin") { pins.unpin(folder) } }
                }
            }
            Label("Home", systemImage: "rectangle.3.group").tag(SidebarSelection.home)
            Section("Library") {
                row(.recents)
                ForEach(LibrarySection.kinds) { row($0) }
            }
            Section("Smart Folders") {
                ForEach(LibrarySection.smartFolders) { row($0) }
            }
            Section("Clean Up") {
                Label("Clean Up", systemImage: "sparkles").tag(SidebarSelection.cleanUp)
                Label("Duplicates", systemImage: "square.on.square").tag(SidebarSelection.duplicates)
                Label("Housekeeping", systemImage: "wand.and.sparkles").tag(SidebarSelection.housekeeping)
            }
            if !pins.savedSearches.isEmpty {
                Section("Saved Searches") {
                    ForEach(pins.savedSearches, id: \.self) { text in
                        Label(text, systemImage: "magnifyingglass")
                            .tag(SidebarSelection.savedSearch(text))
                            .contextMenu { Button("Remove") { pins.removeSearch(text) } }
                    }
                }
            }
        }
        .navigationSplitViewColumnWidth(min: 170, ideal: 200)
    }

    /// The folders that are always in the sidebar.
    private static let folders: [(url: URL, systemImage: String)] = [
        (.homeDirectory, "house"),
        (.desktopDirectory, "menubar.dock.rectangle"),
        (.documentsDirectory, "doc"),
        (.downloadsDirectory, "arrow.down.circle"),
        (URL(filePath: "/Applications", directoryHint: .isDirectory), "app.grid"),
    ]

    private func row(_ section: LibrarySection) -> some View {
        Label(section.title, systemImage: section.systemImage).tag(SidebarSelection.section(section))
    }
}
