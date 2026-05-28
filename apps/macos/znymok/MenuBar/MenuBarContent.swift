import SwiftUI

/// The MVP Menu shown from the menu bar: Take Screenshot, Preferences, and Quit Znymok.
struct MenuBarContent: View {
    @ObservedObject var shell: AppShell

    var body: some View {
        Button("Take Screenshot") {
            shell.takeScreenshot()
        }
        .keyboardShortcut("1", modifiers: [.command, .shift])

        Divider()

        Button("Preferences…") {
            shell.openPreferences()
        }
        .keyboardShortcut(",", modifiers: .command)

        Divider()

        Button("Quit Znymok") {
            shell.quit()
        }
        .keyboardShortcut("q", modifiers: .command)
    }
}
