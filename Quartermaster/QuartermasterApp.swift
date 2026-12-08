import SwiftUI

@main
struct QuartermasterApp: App {
    @AppStorage("viewMode") private var viewMode = ViewMode.grid
    @AppStorage("cardSize") private var cardSize = 130.0

    var body: some Scene {
        WindowGroup {
            MainWindow()
        }
        .commands {
            CommandGroup(before: .sidebar) {
                Button("as Grid") { viewMode = .grid }.keyboardShortcut("1")
                Button("as List") { viewMode = .list }.keyboardShortcut("2")
                Button("Bigger Cards") { cardSize = min(cardSize + 30, 310) }.keyboardShortcut("+")
                Button("Smaller Cards") { cardSize = max(cardSize - 30, 70) }.keyboardShortcut("-")
                Divider()
            }
        }
    }
}
