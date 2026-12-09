import SwiftUI

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
}

@main
struct AmLichApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    @StateObject private var store = Store()
    var body: some Scene {
        WindowGroup("Việc theo âm lịch") {
            ContentView().environmentObject(store)
        }
        .commands { CommandGroup(replacing: .newItem) {} }
    }
}
