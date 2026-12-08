import SwiftUI

/// A large preview and the details of one file.
struct InspectorView: View {
    let item: FileItem?

    var body: some View {
        if let item {
            Form {
                FileThumbnail(url: item.url, size: 200)
                    .frame(maxWidth: .infinity)
                Section {
                    Text(item.name).font(.headline).textSelection(.enabled)
                    LabeledContent("Kind", value: item.kind)
                    LabeledContent("Size", value: item.size.formatted(.byteCount(style: .file)))
                    LabeledContent("Added", value: item.dateAdded.formatted(date: .abbreviated, time: .shortened))
                    LabeledContent("Modified", value: item.dateModified.formatted(date: .abbreviated, time: .shortened))
                    ForEach(FileDetails.rows(for: item), id: \.label) { row in
                        LabeledContent(row.label, value: row.value)
                    }
                    LabeledContent("Where", value: item.url.deletingLastPathComponent().path(percentEncoded: false))
                }
            }
            .formStyle(.grouped)
        } else {
            ContentUnavailableView("No Selection", systemImage: "info.circle")
        }
    }
}

/// The details that only some kinds of file have.
enum FileDetails {
    static func rows(for item: FileItem) -> [(label: String, value: String)] {
        guard let metadata = NSMetadataItem(url: item.url) else { return [] }
        var rows: [(label: String, value: String)] = []
        if let width = metadata.value(forAttribute: NSMetadataItemPixelWidthKey) as? Int,
           let height = metadata.value(forAttribute: NSMetadataItemPixelHeightKey) as? Int {
            rows.append(("Dimensions", "\(width) × \(height)"))
        }
        if let seconds = metadata.value(forAttribute: NSMetadataItemDurationSecondsKey) as? Double {
            rows.append(("Duration", Duration.seconds(seconds).formatted(.time(pattern: .minuteSecond))))
        }
        if let camera = metadata.value(forAttribute: NSMetadataItemAcquisitionModelKey) as? String {
            rows.append(("Camera", camera))
        }
        if let source = item.whereFroms.last.flatMap({ URL(string: $0)?.host() }) {
            rows.append(("Downloaded from", source))
        }
        return rows
    }
}
