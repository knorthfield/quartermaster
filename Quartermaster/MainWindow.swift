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
                HousekeepingView(model: model)
            } else if model.sidebarSelection == .duplicates {
                DuplicatesView()
            } else {
                FileBrowserView(model: model)
            }
        }
        .frame(minWidth: 700, minHeight: 450)
        .toolbar {
            ToolbarItemGroup(placement: .navigation) {
                Button("Back", systemImage: "chevron.left") { model.goBack() }
                    .disabled(!model.canGoBack)
                Button("Forward", systemImage: "chevron.right") { model.goForward() }
                    .disabled(!model.canGoForward)
            }
        }
        .searchable(text: $model.searchText, prompt: "pdfs from last week over 5 mb")
        .searchFocused($isSearchFocused)
        .onChange(of: model.searchFocusRequests) { isSearchFocused = true }
        .onChange(of: RevealRequest.shared.searchText, initial: true) {
            if let text = RevealRequest.shared.take() { model.searchText = text }
        }
        .alert("The action did not work", isPresented: Binding(
            get: { model.fileActionError != nil }, set: { if !$0 { model.fileActionError = nil } })) {
            Button("OK") {}
        } message: {
            Text(model.fileActionError ?? "")
        }
        .focusedSceneValue(model)
    }
}
