import Foundation

/// The folders that the user pinned to the sidebar. Kept in the user defaults.
@MainActor @Observable
final class Pins {
    private(set) var folders: [URL] {
        didSet { defaults.set(folders.map(\.path), forKey: Self.foldersKey) }
    }

    @ObservationIgnored private let defaults: UserDefaults
    private static let foldersKey = "pinnedFolders"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        folders = (defaults.stringArray(forKey: Self.foldersKey) ?? []).map { URL(fileURLWithPath: $0, isDirectory: true) }
    }

    func pin(_ folder: URL) {
        let folder = URL(fileURLWithPath: folder.path, isDirectory: true)
        if !folders.contains(folder) { folders.append(folder) }
    }

    func unpin(_ folder: URL) {
        folders.removeAll { $0.path == folder.path }
    }

    /// Pins the item if it is a folder. If it is a file, pins the folder that contains it.
    func pinFolder(of url: URL) {
        let isFolder = (try? url.resourceValues(forKeys: [.isDirectoryKey, .isPackageKey]))
            .map { $0.isDirectory == true && $0.isPackage != true } ?? false
        pin(isFolder ? url : url.deletingLastPathComponent())
    }
}
