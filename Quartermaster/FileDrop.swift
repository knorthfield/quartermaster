import SwiftUI

/// Makes a view a place to drop files on. The files move into the folder. With Option, they are copied.
private struct FileDrop: ViewModifier {
    let folder: URL
    let model: BrowserModel
    let showsTarget: Bool
    @State private var isTargeted = false

    func body(content: Content) -> some View {
        content
            .background(isTargeted && showsTarget ? Color.accentColor.opacity(0.25) : .clear, in: .rect(cornerRadius: 6))
            .dropDestination(for: URL.self) { urls, _ in
                model.move(urls, to: folder, copy: NSEvent.modifierFlags.contains(.option))
                return true
            } isTargeted: { isTargeted = $0 }
    }
}

extension View {
    /// `folder` is `nil`: the view is not a place to drop files on.
    @ViewBuilder
    func fileDrop(into folder: URL?, model: BrowserModel, showsTarget: Bool = true) -> some View {
        if let folder {
            modifier(FileDrop(folder: folder, model: model, showsTarget: showsTarget))
        } else {
            self
        }
    }
}
