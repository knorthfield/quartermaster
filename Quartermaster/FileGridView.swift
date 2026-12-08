import SwiftUI

struct FileGridView: View {
    let items: [FileItem]
    @Binding var selection: Set<URL>
    let cardSize: CGFloat
    let model: BrowserModel

    private let spacing: CGFloat = 12

    var body: some View {
        GeometryReader { geometry in
            ScrollViewReader { scroller in
                ScrollView {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: cardSize), spacing: spacing)], spacing: spacing) {
                        ForEach(items) { item in
                            FileCard(item: item, size: cardSize, isSelected: selection.contains(item.id))
                                .id(item.id)
                                .gesture(TapGesture(count: 2).onEnded { model.open([item.id]) })
                                .simultaneousGesture(TapGesture().onEnded { select(item) })
                                .draggable(item.url)
                                .fileDrop(into: item.isFolder ? item.url : nil, model: model)
                                .contextMenu {
                                    FileContextMenu(urls: selection.contains(item.id) ? selection : [item.id], model: model)
                                }
                        }
                    }
                    .padding(spacing)
                }
                .focusable()
                .focusEffectDisabled()
                .onMoveCommand { direction in
                    let columns = max(1, Int((geometry.size.width - spacing) / (cardSize + spacing)))
                    guard let target = moveTarget(direction, columns: columns) else { return }
                    selection = [target]
                    scroller.scrollTo(target)
                }
                .onKeyPress(.return) { model.open(selection); return .handled }
            }
        }
    }

    private func select(_ item: FileItem) {
        if NSEvent.modifierFlags.contains(.command) {
            selection.formSymmetricDifference([item.id])
        } else {
            selection = [item.id]
        }
    }

    private func moveTarget(_ direction: MoveCommandDirection, columns: Int) -> URL? {
        guard !items.isEmpty else { return nil }
        guard let current = items.firstIndex(where: { selection.contains($0.id) }) else { return items[0].id }
        let step = switch direction {
        case .left: -1
        case .right: 1
        case .up: -columns
        case .down: columns
        @unknown default: 0
        }
        let target = current + step
        return items.indices.contains(target) ? items[target].id : nil
    }
}

private struct FileCard: View {
    let item: FileItem
    let size: CGFloat
    let isSelected: Bool

    var body: some View {
        VStack(spacing: 6) {
            FileThumbnail(url: item.url, size: size - 16)
            Text(item.name)
                .font(.caption)
                .lineLimit(2)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity, minHeight: 30, alignment: .top)
        }
        .padding(8)
        .background(isSelected ? AnyShapeStyle(.selection) : AnyShapeStyle(.clear), in: .rect(cornerRadius: 10))
        .contentShape(.rect)
    }
}
