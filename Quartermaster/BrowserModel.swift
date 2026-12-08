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

    init() { reload() }

    var title: String {
        switch sidebarSelection {
        case .section(let section): section.title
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

    private func reload() {
        query?.stop()
        selection = []
        switch sidebarSelection {
        case .section(let section):
            query = LibraryQuery(predicate: section.predicate, scopes: section.scopes, newestFirstBy: section.dateAttribute)
        case nil:
            query = nil
        }
    }
}
