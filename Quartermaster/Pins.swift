import Foundation

/// The folders that the user pinned to the sidebar. Kept in the user defaults.
@MainActor @Observable
final class Pins {
    private(set) var folders: [URL] {
        didSet { defaults.set(folders.map(\.path), forKey: Self.foldersKey) }
    }

    /// The texts of the searches that the user saved to the sidebar.
    private(set) var savedSearches: [String] {
        didSet { defaults.set(savedSearches, forKey: Self.searchesKey) }
    }

    @ObservationIgnored private let defaults: UserDefaults
    private static let foldersKey = "pinnedFolders"
    private static let searchesKey = "savedSearches"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        savedSearches = defaults.stringArray(forKey: Self.searchesKey) ?? []
        folders = (defaults.stringArray(forKey: Self.foldersKey) ?? []).map { URL(fileURLWithPath: $0, isDirectory: true) }
    }

    func pin(_ folder: URL) {
        let folder = URL(fileURLWithPath: folder.path, isDirectory: true)
        if !folders.contains(folder) { folders.append(folder) }
    }

    func unpin(_ folder: URL) {
        folders.removeAll { $0.path == folder.path }
    }

    func saveSearch(_ text: String) {
        let text = text.trimmingCharacters(in: .whitespaces)
        if !text.isEmpty, !savedSearches.contains(text) { savedSearches.append(text) }
    }

    func removeSearch(_ text: String) {
        savedSearches.removeAll { $0 == text }
    }

    /// Pins the item if it is a folder. If it is a file, pins the folder that contains it.
    func pinFolder(of url: URL) {
        let isFolder = (try? url.resourceValues(forKeys: [.isDirectoryKey, .isPackageKey]))
            .map { $0.isDirectory == true && $0.isPackage != true } ?? false
        pin(isFolder ? url : url.deletingLastPathComponent())
    }
}
