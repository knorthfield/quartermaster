import SwiftUI

/// A group of files that the user possibly does not need. Each rule is one Spotlight query.
enum CleanUpRule: String, CaseIterable, Identifiable {
    case oldInstallers, forgottenDownloads, oldScreenshots, largeOldVideos, unusedApps

    var id: String { rawValue }

    var title: String {
        switch self {
        case .oldInstallers: "Old Installers"
        case .forgottenDownloads: "Forgotten Downloads"
        case .oldScreenshots: "Old Screenshots"
        case .largeOldVideos: "Large Old Videos"
        case .unusedApps: "Unused Apps"
        }
    }

    var explanation: String {
        switch self {
        case .oldInstallers: "Disk images and installer packages that arrived more than 30 days ago."
        case .forgottenDownloads: "Downloaded files that arrived more than 90 days ago."
        case .oldScreenshots: "Screenshots that are more than 90 days old."
        case .largeOldVideos: "Videos larger than 500 MB that are more than 6 months old."
        case .unusedApps: "Apps that you did not open in the last 6 months."
        }
    }

    var systemImage: String {
        switch self {
        case .oldInstallers: "shippingbox"
        case .forgottenDownloads: "arrow.down.circle"
        case .oldScreenshots: "camera.viewfinder"
        case .largeOldVideos: "film"
        case .unusedApps: "app.dashed"
        }
    }

    var color: Color {
        switch self {
        case .oldInstallers: .brown
        case .forgottenDownloads: .indigo
        case .oldScreenshots: .green
        case .largeOldVideos: .purple
        case .unusedApps: .teal
        }
    }

    func predicate(now: Date = Date()) -> NSPredicate {
        func before(_ attribute: String, days: Int) -> NSPredicate {
            NSPredicate(format: "%K < %@", attribute, now.addingTimeInterval(-Double(days) * 86_400) as NSDate)
        }
        switch self {
        case .oldInstallers:
            return .all([SearchKind.installer.predicate, before("kMDItemDateAdded", days: 30)])
        case .forgottenDownloads:
            return .all([LibrarySection.downloads.predicate, before("kMDItemDateAdded", days: 90)])
        case .oldScreenshots:
            return .all([LibrarySection.screenshots.predicate, before("kMDItemContentCreationDate", days: 90)])
        case .largeOldVideos:
            return .all([LibrarySection.videos.predicate, NSPredicate(format: "kMDItemFSSize > %d", 500_000_000),
                         before("kMDItemContentCreationDate", days: 180)])
        case .unusedApps:
            return .all([LibrarySection.apps.predicate, before("kMDItemLastUsedDate", days: 180)])
        }
    }

    var scopes: [Any] {
        self == .unusedApps ? ["/Applications"] : [NSMetadataQueryUserHomeScope]
    }
}
