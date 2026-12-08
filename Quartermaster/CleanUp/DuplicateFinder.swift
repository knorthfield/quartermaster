import CryptoKit
import Foundation
import Vision

/// Files that are copies of each other. The first file is the suggested one to keep: the oldest.
struct DuplicateGroup: Identifiable, Sendable {
    let id: String
    let files: [FileItem]

    /// The space that the user gets if only one file stays.
    func bytesToFree(keeping keeper: URL) -> Int64 {
        files.filter { $0.url != keeper }.reduce(0) { $0 + $1.size }
    }
}

enum DuplicateFinder {
    /// Groups of files with the same content. Compares the size first, then the SHA-256 of the content.
    /// Skips files that are only in iCloud: a comparison would download them.
    /// - Parameter progress: gets the number of files that are read, and the number of files to read.
    static func identicalFiles(in items: [FileItem],
                               progress: @Sendable (Int, Int) -> Void = { _, _ in }) -> [DuplicateGroup] {
        let sameSize = Dictionary(grouping: items.filter { $0.size > 0 }, by: \.size).values.filter { $0.count > 1 }
        let total = sameSize.reduce(0) { $0 + $1.count }
        var done = 0
        var groups: [DuplicateGroup] = []
        for candidates in sameSize {
            if Task.isCancelled { return [] }
            var byDigest: [String: [FileItem]] = [:]
            for item in candidates where isOnThisMac(item.url) {
                if let digest = sha256(of: item.url) { byDigest[digest, default: []].append(item) }
            }
            done += candidates.count
            progress(done, total)
            groups += byDigest.filter { $0.value.count > 1 }.map { group($0.value, id: $0.key) }
        }
        return largestFirst(groups)
    }

    /// Groups of photos that look almost the same: bursts, edits, and HEIC and JPEG pairs.
    static func similarPhotos(in items: [FileItem],
                              progress: @Sendable (Int, Int) -> Void = { _, _ in }) async -> [DuplicateGroup] {
        var prints: [(item: FileItem, print: FeaturePrintObservation)] = []
        for (index, item) in items.enumerated() where isOnThisMac(item.url) {
            if Task.isCancelled { return [] }
            progress(index, items.count)
            if let print = try? await GenerateImageFeaturePrintRequest().perform(on: item.url) {
                prints.append((item, print))
            }
        }
        var groups: [DuplicateGroup] = []
        var isGrouped = Array(repeating: false, count: prints.count)
        for first in prints.indices where !isGrouped[first] {
            var members = [prints[first].item]
            for other in prints.indices.dropFirst(first + 1) where !isGrouped[other] {
                if let distance = try? prints[first].print.distance(to: prints[other].print), distance < similarPhotoDistance {
                    members.append(prints[other].item)
                    isGrouped[other] = true
                }
            }
            if members.count > 1 { groups.append(group(members, id: prints[first].item.url.path)) }
        }
        return largestFirst(groups)
    }

    /// Measured on real photos: a HEIC and JPEG pair is about 0.07, a smaller copy about 0.2,
    /// and different photos are 0.4 or more.
    static let similarPhotoDistance = 0.25

    private static func group(_ files: [FileItem], id: String) -> DuplicateGroup {
        DuplicateGroup(id: id, files: files.sorted { ($0.dateAdded, $0.url.path) < ($1.dateAdded, $1.url.path) })
    }

    private static func largestFirst(_ groups: [DuplicateGroup]) -> [DuplicateGroup] {
        groups.sorted { $0.bytesToFree(keeping: $0.files[0].url) > $1.bytesToFree(keeping: $1.files[0].url) }
    }

    private static func isOnThisMac(_ url: URL) -> Bool {
        let values = try? url.resourceValues(forKeys: [.isUbiquitousItemKey, .ubiquitousItemDownloadingStatusKey])
        return values?.isUbiquitousItem != true || values?.ubiquitousItemDownloadingStatus == .current
    }

    /// `nil` for a folder or a file that cannot be read.
    private static func sha256(of url: URL) -> String? {
        guard let handle = try? FileHandle(forReadingFrom: url) else { return nil }
        defer { try? handle.close() }
        var hasher = SHA256()
        while let chunk = try? handle.read(upToCount: 1 << 20), !chunk.isEmpty {
            hasher.update(data: chunk)
        }
        return hasher.finalize().map { String(format: "%02x", $0) }.joined()
    }
}
