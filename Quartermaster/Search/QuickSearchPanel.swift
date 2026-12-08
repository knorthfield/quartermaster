import AppKit
import Carbon.HIToolbox
import SwiftUI

/// The state of the Quick Search panel: the text, the results and the selected result.
@MainActor @Observable
final class QuickSearchModel {
    var text = "" {
        didSet { if text != oldValue { reload() } }
    }
    var selectedIndex = 0
    private(set) var query: LibraryQuery?
    /// Changes each time the panel opens, so the view can put the cursor in the text field.
    private(set) var openCount = 0

    static let resultCount = 8

    var items: [FileItem] { query?.items ?? [] }
    var selectedItem: FileItem? { items.indices.contains(selectedIndex) ? items[selectedIndex] : nil }

    func open() {
        text = ""
        openCount += 1
        reload()
    }

    /// With no text: the files that the user opened most recently.
    private func reload() {
        selectedIndex = 0
        if let predicate = SearchQueryParser().parse(text).predicate {
            query = LibraryQuery(predicate: predicate, scopes: LibrarySection.apps.scopes, itemLimit: Self.resultCount)
        } else {
            let recents = LibrarySection.recents
            query = LibraryQuery(predicate: recents.predicate, newestFirstBy: recents.dateAttribute, itemLimit: Self.resultCount)
        }
    }

    func moveSelection(by step: Int) {
        guard !items.isEmpty else { return }
        selectedIndex = min(max(selectedIndex + step, 0), items.count - 1)
    }
}

/// A search text that another part of the app wants a main window to show.
@MainActor @Observable
final class RevealRequest {
    static let shared = RevealRequest()
    private(set) var searchText: String?

    func show(_ text: String) {
        searchText = text
        // Opens the app again: brings it to the front, and makes a window if there is none.
        NSWorkspace.shared.open(Bundle.main.bundleURL)
    }

    /// The first window that asks gets the text.
    func take() -> String? {
        defer { searchText = nil }
        return searchText
    }
}

/// The floating search panel that the global shortcut opens from any app.
@MainActor
final class QuickSearchController: NSObject, NSWindowDelegate {
    static let shared = QuickSearchController()

    private let model = QuickSearchModel()
    private lazy var panel: NSPanel = {
        let panel = NSPanel(contentRect: NSRect(x: 0, y: 0, width: 620, height: 470),
                            styleMask: [.titled, .fullSizeContentView],
                            backing: .buffered, defer: true)
        panel.titleVisibility = .hidden
        panel.titlebarAppearsTransparent = true
        for button in [NSWindow.ButtonType.closeButton, .miniaturizeButton, .zoomButton] {
            panel.standardWindowButton(button)?.isHidden = true
        }
        panel.level = .floating
        panel.isMovableByWindowBackground = true
        panel.hidesOnDeactivate = false
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.delegate = self
        panel.contentView = NSHostingView(rootView: QuickSearchView(model: model, close: { [weak self] in self?.close() }))
        return panel
    }()

    func toggle() {
        if panel.isVisible { close() } else { show() }
    }

    func show() {
        if let screen = NSScreen.main {
            let frame = screen.visibleFrame
            panel.setFrameOrigin(NSPoint(x: frame.midX - panel.frame.width / 2,
                                         y: frame.minY + frame.height * 0.62 - panel.frame.height / 2))
        }
        // The panel must be the key window of the active app, or the text field gets no keys.
        NSApp.activate()
        panel.makeKeyAndOrderFront(nil)
        // After the panel is the key window: the text field can take the focus only then.
        model.open()
    }

    func close() {
        panel.orderOut(nil)
    }

    func windowDidResignKey(_ notification: Notification) {
        close()
    }

    /// Registers ⇧⌘Space for all apps. A Carbon hot key needs no Accessibility permission.
    func registerGlobalShortcut() {
        var eventType = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _, _, _ in
            MainActor.assumeIsolated { QuickSearchController.shared.toggle() }
            return noErr
        }, 1, &eventType, nil, nil)
        var hotKey: EventHotKeyRef?
        let identifier = EventHotKeyID(signature: OSType(0x514D_5352), id: 1)
        RegisterEventHotKey(UInt32(kVK_Space), UInt32(cmdKey | shiftKey), identifier, GetApplicationEventTarget(), 0, &hotKey)
    }
}

struct QuickSearchView: View {
    @Bindable var model: QuickSearchModel
    let close: () -> Void
    @FocusState private var isFieldFocused: Bool

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                TextField("Search your files", text: $model.text)
                    .textFieldStyle(.plain)
                    .focused($isFieldFocused)
                    .onKeyPress(.upArrow) { model.moveSelection(by: -1); return .handled }
                    .onKeyPress(.downArrow) { model.moveSelection(by: 1); return .handled }
                    .onKeyPress(.escape) { close(); return .handled }
                    .onKeyPress(keys: [.return]) { press in act(with: press.modifiers); return .handled }
            }
            .font(.title2)
            .padding(16)
            Divider()
            if model.items.isEmpty {
                ContentUnavailableView(model.query?.isGathering == true ? "Searching…" : "No Files", systemImage: "tray")
                    .frame(maxHeight: .infinity)
            } else {
                VStack(spacing: 2) {
                    ForEach(Array(model.items.enumerated()), id: \.element.id) { index, item in
                        QuickSearchRow(item: item, isSelected: index == model.selectedIndex)
                            .onTapGesture { model.selectedIndex = index; act(with: []) }
                    }
                }
                .padding(8)
                Spacer(minLength: 0)
            }
            Divider()
            Text("↩ Open     ⌘↩ Show in Quartermaster     ⌥↩ Show in Finder")
                .font(.caption)
                .foregroundStyle(.secondary)
                .padding(8)
        }
        .frame(width: 620, height: 470)
        .onChange(of: model.openCount, initial: true) {
            isFieldFocused = false
            Task { isFieldFocused = true }
        }
    }

    private func act(with modifiers: SwiftUI.EventModifiers) {
        guard let item = model.selectedItem else { return }
        if modifiers.contains(.command) {
            RevealRequest.shared.show(model.text.isEmpty ? item.name : model.text)
        } else if modifiers.contains(.option) {
            NSWorkspace.shared.activateFileViewerSelecting([item.url])
        } else {
            NSWorkspace.shared.open(item.url)
        }
        close()
    }
}

private struct QuickSearchRow: View {
    let item: FileItem
    let isSelected: Bool

    var body: some View {
        HStack(spacing: 10) {
            FileThumbnail(url: item.url, size: 28)
            VStack(alignment: .leading, spacing: 1) {
                Text(item.name).lineLimit(1)
                Text(item.url.deletingLastPathComponent().path(percentEncoded: false))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.head)
            }
            Spacer()
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(isSelected ? AnyShapeStyle(.selection) : AnyShapeStyle(.clear), in: .rect(cornerRadius: 8))
        .contentShape(.rect)
    }
}
