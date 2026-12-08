import SwiftUI

/// A fixed section of the sidebar. Each section is one Spotlight query.
enum LibrarySection: String, CaseIterable, Identifiable {
    case recents, images, videos, music, documents, archives, apps, largeFiles, screenshots, downloads

    static let kinds: [LibrarySection] = [.images, .videos, .music, .documents, .archives, .apps]
    static let smartFolders: [LibrarySection] = [.largeFiles, .screenshots, .downloads]
    static let largeFileBytes = 500_000_000
    /// A document conforms to one of these types, or is exactly one of `documentTypes`.
    static let documentTypeTrees = ["public.composite-content", "public.spreadsheet", "public.presentation"]
    static let documentTypes = ["public.plain-text", "public.rtf", "net.daringfireball.markdown"]

    var id: String { rawValue }

    var title: String {
        switch self {
        case .recents: "Recents"
        case .images: "Images"
        case .videos: "Videos"
        case .music: "Music"
        case .documents: "Documents"
        case .archives: "Archives"
        case .apps: "Apps"
        case .largeFiles: "Large Files"
        case .screenshots: "Screenshots"
        case .downloads: "Downloaded From"
        }
    }

    var systemImage: String {
        switch self {
        case .recents: "clock"
        case .images: "photo"
        case .videos: "film"
        case .music: "music.note"
        case .documents: "doc.text"
        case .archives: "archivebox"
        case .apps: "app.grid"
        case .largeFiles: "externaldrive"
        case .screenshots: "camera.viewfinder"
        case .downloads: "arrow.down.circle"
        }
    }

    var color: Color {
        switch self {
        case .recents: .gray
        case .images: .orange
        case .videos: .purple
        case .music: .pink
        case .documents: .blue
        case .archives: .brown
        case .apps: .teal
        case .largeFiles: .red
        case .screenshots: .green
        case .downloads: .indigo
        }
    }

    var predicate: NSPredicate {
        switch self {
        case .recents:
            let monthAgo = Date(timeIntervalSinceNow: -30 * 86_400)
            return NSPredicate.all([
                NSPredicate(format: "kMDItemLastUsedDate > %@", monthAgo as NSDate), Self.isFile])
        case .images: return Self.typeTree("public.image")
        case .videos: return Self.typeTree("public.movie")
        case .music: return Self.typeTree("public.audio")
        case .documents:
            let trees = Self.documentTypeTrees.map(Self.typeTree)
            let types = Self.documentTypes.map {
                NSPredicate(format: "kMDItemContentType == %@", $0)
            }
            // Without packages: an Xcode project is also "composite content".
            return NSPredicate.all([NSPredicate.any(trees + types),
                                    NSPredicate(format: "kMDItemContentTypeTree != 'com.apple.package'")])
        case .archives: return Self.typeTree("public.archive")
        case .apps: return Self.typeTree("com.apple.application-bundle")
        case .largeFiles:
            return NSPredicate.all([
                NSPredicate(format: "kMDItemFSSize > %d", Self.largeFileBytes), Self.isFile])
        case .screenshots: return NSPredicate(format: "kMDItemIsScreenCapture == 1")
        // Each file that a browser or an app downloaded has the addresses that it came from.
        case .downloads: return NSPredicate.all([NSPredicate(format: "kMDItemWhereFroms LIKE '*'"), Self.isFile])
        }
    }

    var scopes: [Any] {
        self == .apps ? ["/Applications", "/System/Applications", NSMetadataQueryUserHomeScope] : [NSMetadataQueryUserHomeScope]
    }

    var dateAttribute: String {
        self == .recents ? NSMetadataItemLastUsedDateKey : NSMetadataItemDateAddedKey
    }

    /// Not a folder and not an app. `NSMetadataQuery` does not accept the `IN` operator.
    static var isFile: NSPredicate {
        NSPredicate(format: "kMDItemContentTypeTree != 'public.folder' AND kMDItemContentTypeTree != 'com.apple.application'")
    }

    private static func typeTree(_ identifier: String) -> NSPredicate {
        NSPredicate(format: "kMDItemContentTypeTree == %@", identifier)
    }
}

enum SidebarSelection: Hashable {
    case home
    case duplicates
    case cleanUp
    case housekeeping
    case cleanUpRule(CleanUpRule)
    case section(LibrarySection)
    case folder(URL)
    case savedSearch(String)
}
