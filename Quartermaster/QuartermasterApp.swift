import SwiftUI

@main
struct QuartermasterApp: App {
    @NSApplicationDelegateAdaptor private var appDelegate: AppDelegate
    @State private var pins = Pins()

    var body: some Scene {
        WindowGroup {
            MainWindow()
                .environment(pins)
        }
        .commands {
            BrowserCommands(pins: pins)
        }
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        // The unit tests run inside the app: do not take the global shortcut.
        guard ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] == nil else { return }
        QuickSearchController.shared.registerGlobalShortcut()
    }
}
