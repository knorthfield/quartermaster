import AppKit
import Testing
@testable import Quartermaster

@MainActor private func writeImage(withText text: String, to url: URL) throws {
    let size = NSSize(width: 900, height: 300)
    let image = NSImage(size: size, flipped: false) { rect in
        NSColor.white.setFill()
        rect.fill()
        (text as NSString).draw(at: NSPoint(x: 40, y: 120), withAttributes: [
            .font: NSFont.systemFont(ofSize: 48), .foregroundColor: NSColor.black,
        ])
        return true
    }
    let bitmap = try #require(image.tiffRepresentation.flatMap(NSBitmapImageRep.init(data:)))
    try #require(bitmap.representation(using: .png, properties: [:])).write(to: url)
}

@MainActor @Test func readsTheTextInAnImageAndFindsItsWords() async throws {
    let url = FileManager.default.temporaryDirectory.appending(path: "\(UUID()).png")
    defer { try? FileManager.default.removeItem(at: url) }
    try writeImage(withText: "Wifi password: aardvark", to: url)

    let text = await TextRecognizer.text(in: url)
    #expect(text.localizedCaseInsensitiveContains("aardvark"))

    let item = FileItem(url: url, name: "shot.png", kind: "", size: 1, dateAdded: .now, dateModified: .now,
                        dateLastUsed: nil, contentType: .png, whereFroms: [])
    #expect(await TextRecognizer.items(in: [item], containing: ["WIFI", "aardvark"]) == [item])
    #expect(await TextRecognizer.items(in: [item], containing: ["wifi", "zebra"]).isEmpty)
}

@Test func aFileThatIsNotAnImageHasNoText() async {
    #expect(await TextRecognizer.text(in: URL(fileURLWithPath: "/etc/hosts")) == "")
}
