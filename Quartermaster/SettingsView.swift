import SwiftUI

struct SettingsView: View {
    @AppStorage("showsMenuBarItem") private var showsMenuBarItem = true
    @AppStorage("usesAppleIntelligence") private var usesAppleIntelligence = true

    var body: some View {
        Form {
            Toggle("Show recent downloads in the menu bar", isOn: $showsMenuBarItem)
            Toggle("Read searches with Apple Intelligence", isOn: $usesAppleIntelligence)
                .disabled(!IntelligentSearch.isAvailable)
            Text(IntelligentSearch.isAvailable
                 ? "The model runs on this Mac. Your searches and files do not leave it."
                 : "Apple Intelligence is not available on this Mac. Quartermaster reads searches with its own rules.")
                .font(.caption)
                .foregroundStyle(.secondary)
            LabeledContent("Quick Search from any app", value: "⇧⌘Space")
        }
        .formStyle(.grouped)
        .frame(width: 460)
    }
}
