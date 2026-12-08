import ServiceManagement
import SwiftUI

struct SettingsView: View {
    @AppStorage("showsMenuBarItem") private var showsMenuBarItem = true
    @AppStorage("usesAppleIntelligence") private var usesAppleIntelligence = true

    @State private var opensAtLogin = SMAppService.mainApp.status == .enabled

    var body: some View {
        Form {
            Toggle("Open Quartermaster at login", isOn: $opensAtLogin)
                .onChange(of: opensAtLogin) {
                    try? opensAtLogin ? SMAppService.mainApp.register() : SMAppService.mainApp.unregister()
                    opensAtLogin = SMAppService.mainApp.status == .enabled
                }
            Text("The housekeeping rules run only while Quartermaster is open.")
                .font(.caption)
                .foregroundStyle(.secondary)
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
