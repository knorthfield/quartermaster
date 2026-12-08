import SwiftUI

struct SidebarView: View {
    @Bindable var model: BrowserModel
    @Environment(Pins.self) private var pins

    var body: some View {
        List(selection: $model.sidebarSelection) {
            Label("Home", systemImage: "house").tag(SidebarSelection.home)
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
            if !pins.folders.isEmpty {
                Section("Pinned") {
                    ForEach(pins.folders, id: \.self) { folder in
                        Label(folder.lastPathComponent, systemImage: "folder")
                            .tag(SidebarSelection.folder(folder))
                            .contextMenu { Button("Unpin") { pins.unpin(folder) } }
                    }
                }
            }
        }
        .navigationSplitViewColumnWidth(min: 170, ideal: 200)
    }

    private func row(_ section: LibrarySection) -> some View {
        Label(section.title, systemImage: section.systemImage).tag(SidebarSelection.section(section))
    }
}
