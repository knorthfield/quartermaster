import SwiftUI

@main
struct QuartermasterApp: App {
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
