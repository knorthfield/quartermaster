import AppKit

/// One column of the column view: a folder and the items in it.
struct FolderColumn {
    let folder: URL
    var items: [FileItem]

    init(_ folder: URL) {
        self.folder = folder
        items = FileItem.contents(of: folder)
    }
}

/// The state of one window: the section that shows, its files and the selected files.
@MainActor @Observable
final class BrowserModel {
    var sidebarSelection: SidebarSelection? = .folder(.homeDirectory) {
        didSet {
            guard sidebarSelection != oldValue else { return }
            if case .savedSearch(let text) = sidebarSelection { searchText = text } else { searchText = "" }
            reload()
            recordLocation()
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
    /// Images that Spotlight did not find, but whose text has the search words.
    private(set) var imageTextMatches: [FileItem] = []
    @ObservationIgnored private var imageTextSearch: Task<Void, Never>?
    /// The number of images that a search reads the text of, newest first.
    static let imageTextSearchLimit = 300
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
    /// Shows the housekeeping rules of the folder in the sidebar on the right.
    var showsHousekeeping = false
    /// The file in the Quick Look panel. `nil`: the panel is closed.
    var quickLookURL: URL? {
        didSet {
            guard let quickLookURL else { return }
            if let index = columns.lastIndex(where: { $0.items.contains { $0.url == quickLookURL } }) {
                if index != selectionColumn || !selection.contains(quickLookURL) { select([quickLookURL], inColumn: index) }
            } else if !selection.contains(quickLookURL) {
                selection = [quickLookURL]
            }
        }
    }
    /// The folders of the column view, the folder of the sidebar first. Empty: the window does not show a folder.
    private(set) var columns: [FolderColumn] = []

    /// A place that Back and Forward can go to: a page of the sidebar and, for a folder, the folders that show.
    private struct Location: Equatable {
        var sidebarSelection: SidebarSelection?
        var folders: [URL] = []
    }
    private var location = Location()
    private var backLocations: [Location] = []
    private var forwardLocations: [Location] = []
    @ObservationIgnored private var isRestoringLocation = false

    init() {
        reload()
        location = Location(sidebarSelection: sidebarSelection, folders: columns.map(\.folder))
    }

    var canGoBack: Bool { !backLocations.isEmpty }
    var canGoForward: Bool { !forwardLocations.isEmpty }

    func goBack() {
        guard let target = backLocations.popLast() else { return }
        forwardLocations.append(location)
        restore(target)
    }

    func goForward() {
        guard let target = forwardLocations.popLast() else { return }
        backLocations.append(location)
        restore(target)
    }

    /// Call after each change of the page or of the folders that show. A new place removes the Forward places.
    private func recordLocation() {
        let new = Location(sidebarSelection: sidebarSelection, folders: columns.map(\.folder))
        guard !isRestoringLocation, new != location else { return }
        backLocations.append(location)
        forwardLocations = []
        location = new
    }

    private func restore(_ target: Location) {
        isRestoringLocation = true
        defer { isRestoringLocation = false }
        sidebarSelection = target.sidebarSelection
        if !target.folders.isEmpty {
            columns = target.folders.map { FolderColumn($0) }
            selection = []
        }
        location = target
    }

    /// Shows a folder of the path bar. A folder above the folder of the sidebar becomes the first folder.
    func showFolder(_ url: URL) {
        if let index = columns.firstIndex(where: { $0.folder.path == url.path }) {
            columns.removeSubrange((index + 1)...)
            selection = []
            recordLocation()
        } else {
            sidebarSelection = .folder(url)
        }
    }

    var isSearching: Bool { searchQuery != nil }

    func focusSearch() { searchFocusRequests += 1 }

    var title: String {
        if isSearching { return "Search" }
        return switch sidebarSelection {
        case .home: "Home"
        case .duplicates: "Duplicates"
        case .cleanUp: "Clean Up"
        case .housekeeping: "Housekeeping"
        case .cleanUpRule(let rule): rule.title
        case .section(let section): section.title
        case .folder(let url): (columns.last?.folder ?? url).lastPathComponent
        case .savedSearch(let text): text
        case nil: "Quartermaster"
        }
    }

    var items: [FileItem] {
        if !columns.isEmpty {
            let items = columns[selectionColumn].items
            return sortOrder.isEmpty ? items : items.sorted(using: sortOrder)
        }
        guard let query else { return [] }
        var items = query.items
        let found = Set(items.map(\.id))
        items += imageTextMatches.filter { !found.contains($0.id) }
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

    /// The column that has the selected items. A selected folder has its own column after this one.
    private var selectionColumn: Int {
        columns.count > 1 && selection == [columns[columns.count - 1].folder] ? columns.count - 2 : columns.count - 1
    }

    /// The selected items of one column. In a column that is not the last, this is the folder of the next column.
    func selection(inColumn index: Int) -> Set<URL> {
        if index + 1 < columns.count { return [columns[index + 1].folder] }
        return index == selectionColumn ? selection : []
    }

    /// Selects items in one column. The columns after it go away, and one selected folder opens as the next column.
    func select(_ urls: Set<URL>, inColumn index: Int) {
        guard columns.indices.contains(index), urls != selection || index != selectionColumn else { return }
        columns.removeSubrange((index + 1)...)
        selection = urls
        if urls.count == 1, let item = columns[index].items.first(where: { $0.url == urls.first }), item.isFolder {
            columns.append(FolderColumn(item.url))
        }
        recordLocation()
    }

    /// Reads the folders of the columns again. A column goes away if its folder is not there now.
    func refreshColumns() {
        guard let root = columns.first?.folder else { return }
        var refreshed = [FolderColumn(root)]
        for column in columns.dropFirst() {
            guard refreshed[refreshed.count - 1].items.contains(where: { $0.url == column.folder }) else { break }
            refreshed.append(FolderColumn(column.folder))
        }
        columns = refreshed
        selection.formIntersection(columns.flatMap(\.items).map(\.url))
    }

    /// One folder opens in the window. Other items open in their apps.
    func open(_ urls: Set<URL>) {
        if urls.count == 1, let folder = items.first(where: { $0.url == urls.first && $0.isFolder }) {
            columns.removeSubrange((selectionColumn + 1)...)
            columns.append(FolderColumn(folder.url))
            selection = []
            recordLocation()
        } else {
            for url in urls { NSWorkspace.shared.open(url) }
        }
    }

    /// The window can go to the folder that contains the folder that shows. Not from the folder of the sidebar.
    var canShowEnclosingFolder: Bool { columns.count > 1 && selectionColumn == columns.count - 1 }

    /// Shows the folder that contains the folder that shows, with that folder selected.
    func showEnclosingFolder() {
        guard canShowEnclosingFolder else { return }
        selection = [columns.removeLast().folder]
        recordLocation()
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
        refreshColumns()
    }

    /// The item that the Rename dialog shows. `nil`: no dialog.
    var renameTarget: URL?
    /// Why a file action did not work. `nil`: no message.
    var fileActionError: String?

    /// Makes a folder in the folder that shows, selects it and asks for its name.
    func newFolder() {
        guard let folder = columns.last?.folder else { return }
        var url = folder.appending(path: "untitled folder", directoryHint: .isDirectory)
        var number = 2
        while FileManager.default.fileExists(atPath: url.path) {
            url = folder.appending(path: "untitled folder \(number)", directoryHint: .isDirectory)
            number += 1
        }
        do {
            try FileManager.default.createDirectory(at: url, withIntermediateDirectories: false)
            refreshColumns()
            selectItem(at: url)
            renameTarget = selection.first
        } catch {
            fileActionError = error.localizedDescription
        }
    }

    func rename(_ url: URL, to newName: String) {
        let name = newName.trimmingCharacters(in: .whitespaces)
        guard !name.isEmpty, name != url.lastPathComponent else { return }
        guard !name.contains("/") else {
            fileActionError = "A name cannot contain “/”."
            return
        }
        let destination = url.deletingLastPathComponent().appending(path: name)
        do {
            try FileManager.default.moveItem(at: url, to: destination)
            refreshColumns()
            selectItem(at: destination)
        } catch {
            fileActionError = error.localizedDescription
        }
    }

    /// Moves the items into the folder, or copies them. An item that is already there stays, and a
    /// folder does not go into itself. No item replaces a different item.
    func move(_ urls: [URL], to folder: URL, copy: Bool = false) {
        let folderPath = folder.standardizedFileURL.path
        for url in urls {
            let path = url.standardizedFileURL.path
            guard url.deletingLastPathComponent().standardizedFileURL.path != folderPath,
                  folderPath != path, !folderPath.hasPrefix(path + "/") else { continue }
            let destination = folder.appending(path: url.lastPathComponent)
            do {
                if copy {
                    try FileManager.default.copyItem(at: url, to: destination)
                } else {
                    try FileManager.default.moveItem(at: url, to: destination)
                }
            } catch {
                fileActionError = error.localizedDescription
                break
            }
        }
        refreshColumns()
    }

    /// Moves the items that the user dropped on an item of the list: into a folder, or into the folder that shows.
    func move(_ urls: [URL], droppedOn item: FileItem, copy: Bool) {
        guard let folder = item.isFolder ? item.url : columns.last?.folder else { return }
        move(urls, to: folder, copy: copy)
    }

    /// Selects the item of the folder that shows that has the name of this URL.
    private func selectItem(at url: URL) {
        guard let item = columns.last?.items.first(where: { $0.url.lastPathComponent == url.lastPathComponent }) else { return }
        selection = [item.url]
    }

    private func show(_ parsed: SearchQuery) -> Bool {
        guard let predicate = parsed.predicate else { return false }
        searchQuery = parsed
        query = LibraryQuery(predicate: predicate, scopes: LibrarySection.apps.scopes)
        searchTextInImages(for: parsed)
        return true
    }

    /// Spotlight does not always have the text in images. For a search for images with words,
    /// Vision reads the newest images that agree with the other parts of the search.
    private func searchTextInImages(for parsed: SearchQuery) {
        let imageKinds: Set<SearchKind> = [.image, .screenshot]
        guard !parsed.words.isEmpty, !parsed.kinds.isEmpty, imageKinds.isSuperset(of: parsed.kinds) else { return }
        var withoutWords = parsed
        withoutWords.words = []
        guard let predicate = withoutWords.predicate else { return }
        imageTextSearch = Task {
            let candidates = LibraryQuery(predicate: predicate, itemLimit: Self.imageTextSearchLimit)
            while candidates.isGathering, !Task.isCancelled { try? await Task.sleep(for: .milliseconds(100)) }
            let matches = await TextRecognizer.items(in: candidates.items, containing: parsed.words)
            candidates.stop()
            if !Task.isCancelled { imageTextMatches = matches }
        }
    }

    /// Copies the text in the images and PDFs to the pasteboard.
    func copyText(in urls: Set<URL>) {
        let files = items.filter { urls.contains($0.id) }.map(\.url)
        Task {
            var texts: [String] = []
            for file in files { texts.append(await TextRecognizer.text(in: file)) }
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(texts.filter { !$0.isEmpty }.joined(separator: "\n\n"), forType: .string)
        }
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
        columns = []
        imageTextSearch?.cancel()
        imageTextMatches = []
        if show(SearchQueryParser().parse(searchText)) { return }
        searchQuery = nil
        switch sidebarSelection {
        case .section(let section):
            query = LibraryQuery(predicate: section.predicate, scopes: section.scopes, newestFirstBy: section.dateAttribute)
        case .folder(let url):
            query = nil
            columns = [FolderColumn(url)]
        case .cleanUpRule(let rule):
            query = LibraryQuery(predicate: rule.predicate(), scopes: rule.scopes)
        case .home, .duplicates, .cleanUp, .housekeeping, .savedSearch, nil:
            query = nil
        }
    }
}
