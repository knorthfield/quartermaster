import SwiftUI

@main
struct QuartermasterApp: App {
    @NSApplicationDelegateAdaptor private var appDelegate: AppDelegate
    @State private var pins = Pins()
    @AppStorage("showsMenuBarItem") private var showsMenuBarItem = true

    var body: some Scene {
        WindowGroup {
            MainWindow()
                .environment(pins)
        }
        .commands {
            BrowserCommands(pins: pins)
        }
        MenuBarExtra("Quartermaster", systemImage: "tray.full", isInserted: $showsMenuBarItem) {
            RecentDownloadsMenu()
        }
        .menuBarExtraStyle(.window)
        Settings {
            SettingsView()
        }
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let updateRelauncher = UpdateRelauncher()

    func applicationDidFinishLaunching(_ notification: Notification) {
        // The unit tests run inside the app: do not take the global shortcut.
        guard ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] == nil else { return }
        QuickSearchController.shared.registerGlobalShortcut()
        Housekeeper.shared.start()
        updateRelauncher.start()
    }
}
