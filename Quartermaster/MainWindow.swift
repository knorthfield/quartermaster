import SwiftUI

struct MainWindow: View {
    @State private var model = BrowserModel()

    var body: some View {
        NavigationSplitView {
            SidebarView(model: model)
        } detail: {
            FileBrowserView(model: model)
        }
        .frame(minWidth: 700, minHeight: 450)
        .focusedSceneValue(model)
    }
}
