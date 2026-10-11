import SwiftUI

@main
struct LayaLocalApp: App {
    @StateObject private var state = AppState()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(state)
                .frame(width: 170, height: 256)
        }
        .defaultSize(width: 170, height: 256)
        .windowResizability(.contentSize)
        .windowStyle(.hiddenTitleBar)

        MenuBarExtra("Laya Local", systemImage: "brain.head.profile") {
            MenuBarView()
                .environmentObject(state)
        }
        .menuBarExtraStyle(.menu)
    }
}
