import QuickLookThumbnailing
import SwiftUI

/// The Quick Look thumbnail of a file, or its icon until the thumbnail is ready.
struct FileThumbnail: View {
    let url: URL
    let size: CGFloat
    @State private var image: NSImage?

    var body: some View {
        Image(nsImage: image ?? NSWorkspace.shared.icon(forFile: url.path))
            .resizable()
            .aspectRatio(contentMode: .fit)
            .frame(width: size, height: size)
            .task(id: url) { image = await Self.thumbnail(of: url, size: size) }
    }

    private static let cache = NSCache<NSURL, NSImage>()

    private static func thumbnail(of url: URL, size: CGFloat) async -> NSImage? {
        if let cached = cache.object(forKey: url as NSURL), cached.size.width >= size { return cached }
        let request = QLThumbnailGenerator.Request(fileAt: url, size: CGSize(width: size, height: size),
                                                   scale: 2, representationTypes: .thumbnail)
        guard let image = try? await QLThumbnailGenerator.shared.generateBestRepresentation(for: request).nsImage else { return nil }
        cache.setObject(image, forKey: url as NSURL)
        return image
    }
}
