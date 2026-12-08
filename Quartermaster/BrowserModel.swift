import AppKit

/// The state of one window: the section that shows, its files and the selected files.
@MainActor @Observable
final class BrowserModel {
    var sidebarSelection: SidebarSelection? = .home {
        didSet {
            guard sidebarSelection != oldValue else { return }
            if case .savedSearch(let text) = sidebarSelection { searchText = text } else { searchText = "" }
            reload()
        }
    }
    /// The text in the search field. When it is not empty, the window shows the search results.
    var searchText = "" {
        didSet {
            guard searchText != oldValue else { return }
            reload()
            refineSearchWithAppleIntelligence()
        }
    }
    @ObservationIgnored private var understanding: Task<Void, Never>?
    /// What the parser understood from `searchText`. `nil`: no search.
    private(set) var searchQuery: SearchQuery?
    /// Changes each time the user asks for the search field.
    private(set) var searchFocusRequests = 0
    var selection: Set<URL> = []
    /// Shows only the files that were downloaded from this source. `nil`: all files.
    var sourceFilter: String?
    /// Empty: the order of the query (newest first).
    var sortOrder: [KeyPathComparator<FileItem>] = []
    private(set) var query: LibraryQuery?
    var showsInspector = false
    /// The file in the Quick Look panel. `nil`: the panel is closed.
    var quickLookURL: URL? {
        didSet { if let quickLookURL, !selection.contains(quickLookURL) { selection = [quickLookURL] } }
    }

    init() { reload() }

    var isSearching: Bool { searchQuery != nil }

    func focusSearch() { searchFocusRequests += 1 }

    var title: String {
        if isSearching { return "Search" }
        return switch sidebarSelection {
        case .home: "Home"
        case .duplicates: "Duplicates"
        case .cleanUp: "Clean Up"
        case .cleanUpRule(let rule): rule.title
        case .section(let section): section.title
        case .folder(let url): url.lastPathComponent
        case .savedSearch(let text): text
        case nil: "Quartermaster"
        }
    }

    var items: [FileItem] {
        guard let query else { return [] }
        var items = query.items
        if let sourceFilter { items = items.filter { DownloadSource.name(for: $0.whereFroms) == sourceFilter } }
        return sortOrder.isEmpty ? items : items.sorted(using: sortOrder)
    }

    /// The download sources of the files in the list, the source with the most files first.
    var sources: [(name: String, count: Int)] {
        DownloadSource.counts(in: query?.items ?? [])
    }

    func showDownloads(from source: String) {
        sidebarSelection = .section(.downloads)
        sourceFilter = source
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

    private func show(_ parsed: SearchQuery) -> Bool {
        guard let predicate = parsed.predicate else { return false }
        searchQuery = parsed
        query = LibraryQuery(predicate: predicate, scopes: LibrarySection.apps.scopes)
        return true
    }

    /// The rules give a result immediately. If they did not understand all the words, the on-device
    /// model reads the text too, and its result replaces the result of the rules.
    private func refineSearchWithAppleIntelligence() {
        understanding?.cancel()
        let text = searchText
        guard searchQuery?.words.isEmpty == false, IntelligentSearch.isAvailable,
              UserDefaults.standard.object(forKey: "usesAppleIntelligence") as? Bool ?? true else { return }
        understanding = Task {
            try? await Task.sleep(for: .milliseconds(500))
            guard !Task.isCancelled, let understood = try? await IntelligentSearch.understand(text),
                  !Task.isCancelled, text == searchText else { return }
            let refined = SearchQueryParser().query(from: understood)
            if refined != searchQuery { _ = show(refined) }
        }
    }

    private func reload() {
        selection = []
        sourceFilter = nil
        if show(SearchQueryParser().parse(searchText)) { return }
        searchQuery = nil
        switch sidebarSelection {
        case .section(let section):
            query = LibraryQuery(predicate: section.predicate, scopes: section.scopes, newestFirstBy: section.dateAttribute)
        case .folder(let url):
            query = LibraryQuery(predicate: NSPredicate(format: "kMDItemContentTypeTree != 'public.folder'"), scopes: [url])
        case .cleanUpRule(let rule):
            query = LibraryQuery(predicate: rule.predicate(), scopes: rule.scopes)
        case .home, .duplicates, .cleanUp, .savedSearch, nil:
            query = nil
        }
    }
}
