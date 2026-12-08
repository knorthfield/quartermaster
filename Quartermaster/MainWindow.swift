import SwiftUI

struct MainWindow: View {
    @State private var model = BrowserModel()
    @FocusState private var isSearchFocused: Bool

    var body: some View {
        NavigationSplitView {
            SidebarView(model: model)
        } detail: {
            if model.sidebarSelection == .home, !model.isSearching {
                HomeView(model: model)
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
