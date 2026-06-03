import SwiftUI

@main
struct ZnymokApp: App {
    @StateObject private var components = AppComponents()

    var body: some Scene {
        MenuBarExtra("Znymok", systemImage: "camera.viewfinder") {
            MenuBarContent(shell: components.shell)
        }
        .menuBarExtraStyle(.menu)
    }
}
