import SwiftUI

struct SidebarView: View {
    @Bindable var model: BrowserModel

    var body: some View {
        List(selection: $model.sidebarSelection) {
            Section("Library") {
                row(.recents)
                ForEach(LibrarySection.kinds) { row($0) }
            }
            Section("Smart Folders") {
                ForEach(LibrarySection.smartFolders) { row($0) }
            }
        }
        .navigationSplitViewColumnWidth(min: 170, ideal: 200)
    }

    private func row(_ section: LibrarySection) -> some View {
        Label(section.title, systemImage: section.systemImage).tag(SidebarSelection.section(section))
    }
}
