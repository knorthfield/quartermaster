import SwiftUI

/// The menu commands that act on the front window.
struct BrowserCommands: Commands {
    let pins: Pins
    @FocusedValue(BrowserModel.self) private var model
    @AppStorage("viewMode") private var viewMode = ViewMode.grid
    @AppStorage("cardSize") private var cardSize = 130.0

    var body: some Commands {
        CommandGroup(after: .newItem) {
            Button("Pin Folder…") { chooseFolderToPin() }
            Divider()
            Button("Open") { model?.open(selection) }
                .keyboardShortcut("o")
                .disabled(selection.isEmpty)
            Button("Show in Finder") { model?.showInFinder(selection) }
                .keyboardShortcut("r", modifiers: [.command, .shift])
                .disabled(selection.isEmpty)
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
            Button("Home Folder") { model?.sidebarSelection = .folder(.homeDirectory) }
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
            Button("as Grid") { viewMode = .grid }.keyboardShortcut("1")
            Button("as List") { viewMode = .list }.keyboardShortcut("2")
            Button("Bigger Cards") { cardSize = min(cardSize + 30, 310) }.keyboardShortcut("+")
            Button("Smaller Cards") { cardSize = max(cardSize - 30, 70) }.keyboardShortcut("-")
            Divider()
            Button(model?.showsInspector == true ? "Hide Inspector" : "Show Inspector") { model?.showsInspector.toggle() }
                .keyboardShortcut("i")
                .disabled(model == nil)
            Divider()
        }
    }

    private var selection: Set<URL> { model?.selection ?? [] }

    private func chooseFolderToPin() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.prompt = "Pin"
        if panel.runModal() == .OK, let url = panel.url { pins.pin(url) }
    }
}
