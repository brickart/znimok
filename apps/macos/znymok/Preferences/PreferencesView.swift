import AppKit
import SwiftUI

/// The tiny native MVP Preferences surface. Intentionally limited to the Screenshot Shortcut plus
/// the app version — no appearance, export, AI, or history settings.
struct PreferencesView: View {
    @ObservedObject var model: PreferencesModel

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Preferences")
                .font(.headline)

            HStack(spacing: 12) {
                Text("Screenshot Shortcut")
                Spacer()
                ShortcutRecorder(model: model)
            }

            Divider()

            Text("Znymok \(Self.appVersion)")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        .padding(20)
        .frame(width: 360)
    }

    private static var appVersion: String {
        let info = Bundle.main.infoDictionary
        let version = info?["CFBundleShortVersionString"] as? String ?? "1.0"
        return version
    }
}

/// A native-feeling shortcut recorder: click to arm, then the next modifier+key combo is captured.
/// Escape cancels recording. Invalid combos are ignored so recording stays armed until a usable
/// shortcut is pressed. Reset returns to the development default.
struct ShortcutRecorder: View {
    @ObservedObject var model: PreferencesModel
    @State private var isRecording = false
    @State private var monitor: Any?

    var body: some View {
        HStack(spacing: 8) {
            Button(action: toggleRecording) {
                Text(isRecording ? "Press shortcut…" : model.screenshotShortcut.displayString)
                    .frame(minWidth: 90)
            }
            .help("Click, then press the key combination you want for taking a screenshot.")

            if model.screenshotShortcut != .developmentDefault {
                Button("Reset", action: model.resetToDefault)
                    .help("Restore the default Cmd+Shift+1 shortcut.")
            }
        }
        .onDisappear(perform: stopRecording)
    }

    private func toggleRecording() {
        if isRecording {
            stopRecording()
        } else {
            startRecording()
        }
    }

    private func startRecording() {
        isRecording = true
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            handle(event)
            return nil
        }
    }

    private func stopRecording() {
        isRecording = false
        if let monitor {
            NSEvent.removeMonitor(monitor)
        }
        monitor = nil
    }

    private func handle(_ event: NSEvent) {
        // Escape cancels recording without changing the shortcut.
        if event.keyCode == 53 {
            stopRecording()
            return
        }
        let candidate = ScreenshotShortcut(
            keyCode: Int(event.keyCode),
            character: event.charactersIgnoringModifiers ?? "",
            modifiers: ShortcutModifiers(event.modifierFlags)
        )
        if model.updateShortcut(candidate) {
            stopRecording()
        }
    }
}

private extension ShortcutModifiers {
    /// Maps AppKit's `NSEvent.ModifierFlags` onto the AppKit-free modifier model.
    init(_ flags: NSEvent.ModifierFlags) {
        var modifiers: ShortcutModifiers = []
        if flags.contains(.control) { modifiers.insert(.control) }
        if flags.contains(.option) { modifiers.insert(.option) }
        if flags.contains(.shift) { modifiers.insert(.shift) }
        if flags.contains(.command) { modifiers.insert(.command) }
        self = modifiers
    }
}
