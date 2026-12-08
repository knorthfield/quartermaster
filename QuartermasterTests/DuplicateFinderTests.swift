import Foundation
import Testing
@testable import Quartermaster

private func makeFolder() throws -> URL {
    let folder = FileManager.default.temporaryDirectory.appending(path: "\(UUID())", directoryHint: .isDirectory)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    return folder
}

private func item(_ url: URL, added: TimeInterval = 0) throws -> FileItem {
    let size = try url.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0
    return FileItem(url: url, name: url.lastPathComponent, kind: "", size: Int64(size),
                    dateAdded: Date(timeIntervalSince1970: added), dateModified: .now, dateLastUsed: nil,
                    contentType: nil, whereFroms: [])
}

@Test func filesWithTheSameContentAreOneGroup() throws {
    let folder = try makeFolder()
    defer { try? FileManager.default.removeItem(at: folder) }
    let content = Data(repeating: 7, count: 5000)
    var sameSizeOtherContent = content
    sameSizeOtherContent[100] = 8
    let files = try [("original", content, 1.0), ("copy", content, 3.0), ("second copy", content, 2.0),
                     ("different", sameSizeOtherContent, 0.0), ("unique", Data(repeating: 1, count: 30), 0.0)]
        .map { name, data, added in
            let url = folder.appending(path: name)
            try data.write(to: url)
            return try item(url, added: added)
        }

    let groups = DuplicateFinder.identicalFiles(in: files)

    #expect(groups.count == 1)
    // The oldest file is first: it is the suggested file to keep.
    #expect(groups[0].files.map(\.name) == ["original", "second copy", "copy"])
    #expect(groups[0].bytesToFree(keeping: groups[0].files[0].url) == 10_000)
}

@Test func emptyFilesAndFoldersAreNotDuplicates() throws {
    let folder = try makeFolder()
    defer { try? FileManager.default.removeItem(at: folder) }
    let files = try ["a", "b"].map { name in
        let url = folder.appending(path: name)
        try Data().write(to: url)
        return try item(url)
    }
    #expect(DuplicateFinder.identicalFiles(in: files).isEmpty)
}
