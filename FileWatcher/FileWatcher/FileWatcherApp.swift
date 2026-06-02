import SwiftUI

@main
struct FileWatcherApp: App {
    @StateObject private var fileMonitor = FileMonitor()
    
    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(fileMonitor)
                .frame(minWidth: 800, minHeight: 600)
        }
        .windowStyle(.titleBar)
    }
}
