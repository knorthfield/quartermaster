import Foundation
import Testing
@testable import Quartermaster

@Test func aFolderGivesItsItemsByNameWithoutTheHiddenItems() throws {
    let folder = FileManager.default.temporaryDirectory.appending(path: "\(UUID())", directoryHint: .isDirectory)
    defer { try? FileManager.default.removeItem(at: folder) }
    for name in ["Photos", "Notes.app"] {
        try FileManager.default.createDirectory(at: folder.appending(path: name), withIntermediateDirectories: true)
    }
    for name in ["b10.txt", "b2.txt", ".hidden"] {
        try Data("x".utf8).write(to: folder.appending(path: name))
    }

    let items = FileItem.contents(of: folder)

    #expect(items.map(\.url.lastPathComponent) == ["b2.txt", "b10.txt", "Notes.app", "Photos"])
    #expect(items.filter(\.isFolder).map(\.url.lastPathComponent) == ["Photos"])
    #expect(items.first?.size == 1)
}

@Test func aFolderThatCannotBeReadIsEmpty() {
    #expect(FileItem.contents(of: URL(fileURLWithPath: "/no/such/folder")).isEmpty)
}
