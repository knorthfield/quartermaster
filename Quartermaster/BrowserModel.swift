import AppKit

/// The state of one window: the section that shows, its files and the selected files.
@MainActor @Observable
final class BrowserModel {
    var sidebarSelection: SidebarSelection? = .section(.recents) {
        didSet { if sidebarSelection != oldValue { reload() } }
    }
    var selection: Set<URL> = []
    /// Empty: the order of the query (newest first).
    var sortOrder: [KeyPathComparator<FileItem>] = []
    private(set) var query: LibraryQuery?
    var showsInspector = false
    /// The file in the Quick Look panel. `nil`: the panel is closed.
    var quickLookURL: URL? {
        didSet { if let quickLookURL, !selection.contains(quickLookURL) { selection = [quickLookURL] } }
    }

    init() { reload() }

    var title: String {
        switch sidebarSelection {
        case .section(let section): section.title
        case .folder(let url): url.lastPathComponent
        case nil: "Quartermaster"
        }
    }

    var items: [FileItem] {
        guard let query else { return [] }
        return sortOrder.isEmpty ? query.items : query.items.sorted(using: sortOrder)
    }

    var selectedItems: [FileItem] { items.filter { selection.contains($0.id) } }

    func open(_ urls: Set<URL>) {
        for url in urls { NSWorkspace.shared.open(url) }
    }

    func toggleQuickLook() {
        quickLookURL = quickLookURL == nil ? selectedItems.first?.url : nil
    }

    func showInFinder(_ urls: Set<URL>) {
        NSWorkspace.shared.activateFileViewerSelecting(Array(urls))
    }

    func copy(_ urls: Set<URL>) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.writeObjects(urls.map { $0 as NSURL })
    }

    func copyPaths(of urls: Set<URL>) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(urls.map(\.path).sorted().joined(separator: "\n"), forType: .string)
    }

    /// Files go to the Trash only. Quartermaster never deletes a file.
    func moveToTrash(_ urls: Set<URL>) {
        for url in urls { try? FileManager.default.trashItem(at: url, resultingItemURL: nil) }
        selection.subtract(urls)
    }

    private func reload() {
        query?.stop()
        selection = []
        switch sidebarSelection {
        case .section(let section):
            query = LibraryQuery(predicate: section.predicate, scopes: section.scopes, newestFirstBy: section.dateAttribute)
        case .folder(let url):
            query = LibraryQuery(predicate: NSPredicate(format: "kMDItemContentTypeTree != 'public.folder'"), scopes: [url])
        case nil:
            query = nil
        }
    }
}
