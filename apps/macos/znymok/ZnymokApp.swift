import SwiftUI

@main
struct ZnymokApp: App {
    @StateObject private var shell = makeLiveAppShell()

    var body: some Scene {
        MenuBarExtra("Znymok", systemImage: "camera.viewfinder") {
            MenuBarContent(shell: shell)
        }
        .menuBarExtraStyle(.menu)
    }
}
