import SwiftUI

struct MainWindow: View {
    @State private var model = BrowserModel()
    @FocusState private var isSearchFocused: Bool

    var body: some View {
        NavigationSplitView {
            SidebarView(model: model)
        } detail: {
            if model.isSearching {
                FileBrowserView(model: model)
            } else if model.sidebarSelection == .home {
                HomeView(model: model)
            } else if model.sidebarSelection == .cleanUp {
                ScrollView { CleanUpCards(model: model).padding(20).frame(maxWidth: .infinity, alignment: .leading) }
                    .navigationTitle("Clean Up")
            } else if model.sidebarSelection == .housekeeping {
                HousekeepingView()
            } else if model.sidebarSelection == .duplicates {
                DuplicatesView()
            } else if case .folder = model.sidebarSelection {
                ColumnBrowserView(model: model)
            } else {
                FileBrowserView(model: model)
            }
        }
        .frame(minWidth: 700, minHeight: 450)
        .searchable(text: $model.searchText, prompt: "pdfs from last week over 5 mb")
        .searchFocused($isSearchFocused)
        .onChange(of: model.searchFocusRequests) { isSearchFocused = true }
        .onChange(of: RevealRequest.shared.searchText, initial: true) {
            if let text = RevealRequest.shared.take() { model.searchText = text }
        }
        .focusedSceneValue(model)
    }
}
