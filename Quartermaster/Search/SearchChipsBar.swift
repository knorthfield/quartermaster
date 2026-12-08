import SwiftUI

/// Shows how Quartermaster read the search text, and lets the user save the search.
struct SearchChipsBar: View {
    let query: SearchQuery
    let text: String
    @Environment(Pins.self) private var pins

    var body: some View {
        HStack(spacing: 6) {
            Text("Understood as").foregroundStyle(.secondary)
            ForEach(query.chips, id: \.self) { chip in
                Text(chip)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(.tint.opacity(0.18), in: .capsule)
            }
            Spacer()
            Button("Save Search", systemImage: "plus") { pins.saveSearch(text) }
                .disabled(pins.savedSearches.contains(text.trimmingCharacters(in: .whitespaces)))
        }
        .font(.callout)
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(.bar)
    }
}
