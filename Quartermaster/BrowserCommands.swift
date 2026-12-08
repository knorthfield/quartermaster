import SwiftUI

/// The menu commands that act on the front window.
struct BrowserCommands: Commands {
    let pins: Pins
    @FocusedValue(BrowserModel.self) private var model
    @AppStorage("viewMode") private var viewMode = ViewMode.grid
    @AppStorage("folderViewMode") private var folderViewMode = ViewMode.columns
    @AppStorage("showsPathBar") private var showsPathBar = true
    @AppStorage("cardSize") private var cardSize = 130.0

    var body: some Commands {
        CommandGroup(after: .newItem) {
            Button("New Folder") { model?.newFolder() }
                .keyboardShortcut("n", modifiers: [.command, .shift])
                .disabled(!showsFolder)
            Button("Pin Folder…") { chooseFolderToPin() }
            Divider()
            Button("Open") { model?.open(selection) }
                .keyboardShortcut("o")
                .disabled(selection.isEmpty)
            Button("Show in Finder") { model?.showInFinder(selection) }
                .keyboardShortcut("r", modifiers: [.command, .shift])
                .disabled(selection.isEmpty)
            Button("Rename…") { model?.renameTarget = selection.first }
                .disabled(selection.count != 1)
            Button("Move to Trash") { model?.moveToTrash(selection) }
                .keyboardShortcut(.delete)
                .disabled(selection.isEmpty)
        }
        CommandGroup(after: .pasteboard) {
            Button("Copy Text in Image or PDF") { model?.copyText(in: selection) }
                .keyboardShortcut("c", modifiers: [.command, .shift])
                .disabled(selection.isEmpty)
        }
        CommandGroup(after: .textEditing) {
            Button("Find") { model?.focusSearch() }
                .keyboardShortcut("f")
                .disabled(model == nil)
            Button("Quick Search") { QuickSearchController.shared.toggle() }
                .keyboardShortcut(.space, modifiers: [.command, .shift])
        }
        CommandMenu("Go") {
            Button("Back") { model?.goBack() }
                .keyboardShortcut("[")
                .disabled(model?.canGoBack != true)
            Button("Forward") { model?.goForward() }
                .keyboardShortcut("]")
                .disabled(model?.canGoForward != true)
            Button("Enclosing Folder") { model?.showEnclosingFolder() }
                .keyboardShortcut(.upArrow)
                .disabled(model?.canShowEnclosingFolder != true || folderViewMode == .columns)
            Button("Home Folder") { model?.sidebarSelection = .folder(.homeDirectory) }
            Divider()
            Button("Home") { model?.sidebarSelection = .home }
                .keyboardShortcut("h", modifiers: [.command, .shift])
            Button("Downloaded From") { model?.sidebarSelection = .section(.downloads) }
                .keyboardShortcut("j", modifiers: [.command, .shift])
            Button("Clean Up") { model?.sidebarSelection = .cleanUp }
                .keyboardShortcut("k", modifiers: [.command, .shift])
            Button("Housekeeping") { model?.sidebarSelection = .housekeeping }
            Button("Duplicates") { model?.sidebarSelection = .duplicates }
                .keyboardShortcut("d", modifiers: [.command, .shift])
        }
        CommandGroup(before: .sidebar) {
            Button("as Grid") { setViewMode(.grid) }.keyboardShortcut("1")
            Button("as List") { setViewMode(.list) }.keyboardShortcut("2")
            Button("as Columns") { folderViewMode = .columns }.keyboardShortcut("3").disabled(!showsFolder)
            Button(showsPathBar ? "Hide Path Bar" : "Show Path Bar") { showsPathBar.toggle() }
                .keyboardShortcut("/")
            Button("Bigger Cards") { cardSize = min(cardSize + 30, 310) }.keyboardShortcut("+")
            Button("Smaller Cards") { cardSize = max(cardSize - 30, 70) }.keyboardShortcut("-")
            Divider()
            Button(model?.showsHousekeeping == true ? "Hide Housekeeping Rules" : "Show Housekeeping Rules") { model?.showsHousekeeping.toggle() }
                .keyboardShortcut("h", modifiers: [.command, .control])
                .disabled(!showsFolder)
            Divider()
        }
    }

    private var selection: Set<URL> { model?.selection ?? [] }
    private var showsFolder: Bool { model?.columns.isEmpty == false }

    /// A folder has its own view mode, because only a folder can show as columns.
    private func setViewMode(_ mode: ViewMode) {
        if showsFolder { folderViewMode = mode } else { viewMode = mode }
    }

    private func chooseFolderToPin() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.prompt = "Pin"
        if panel.runModal() == .OK, let url = panel.url { pins.pin(url) }
    }
}
