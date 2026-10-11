import SwiftUI

@main
struct LayaLocalApp: App {
    @StateObject private var state = AppState()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(state)
                .frame(minWidth: 840, minHeight: 580)
        }
        .defaultSize(width: 900, height: 620)
        .windowResizability(.contentSize)

        MenuBarExtra("Laya Local", systemImage: "brain.head.profile") {
            MenuBarView()
                .environmentObject(state)
        }
        .menuBarExtraStyle(.menu)
    }
}
