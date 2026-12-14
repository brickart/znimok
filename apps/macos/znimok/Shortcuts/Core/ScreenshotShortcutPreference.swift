import Combine
import Foundation

/// What the Settings UI needs from the current **Screenshot Shortcut**: read it, and replace it
/// when the **Shortcut Recorder** commits (or Reset returns to Cmd+Shift+1). The Settings view model
/// keeps no copy of its own; `ScreenshotShortcutPreference` is the one implementation. Tests and
/// previews can substitute a stub.
@MainActor
protocol ScreenshotShortcutService: AnyObject {
    /// The Screenshot Shortcut in effect right now.
    var shortcut: Shortcut { get }
    /// Make `shortcut` the current one: persist it and pass it on to the global hotkey.
    func set(_ shortcut: Shortcut)
    /// Raise or lower the "recording in progress" flag. While it is up the global hotkey is off, so
    /// pressing the current Screenshot Shortcut is recorded instead of starting a capture.
    func setRecording(_ isRecording: Bool)
}

/// What the global hotkey should be doing right now, derived from the **Screenshot Shortcut** and
/// whether a **Shortcut Recorder** recording is in progress: off while recording, otherwise on and
/// bound to the current combo.
enum HotkeyBinding: Equatable {
    /// A recording is in progress: the hotkey must not fire.
    case suspended
    /// No recording: the hotkey is on and bound to this combo.
    case bound(Shortcut)
}

extension ShortcutMonitor {
    /// Put the monitor into the state `binding` asks for. `.bound` rebinds before resuming, so the
    /// hotkey comes back on already bound to the current combo. Never calls `start`: a monitor that
    /// never started (Accessibility missing) stays off, and its suspend/resume are no-ops.
    func follow(_ binding: HotkeyBinding) {
        switch binding {
        case .suspended:
            suspend()
        case .bound(let shortcut):
            update(to: shortcut)
            resume()
        }
    }
}

/// The one owner of the current **Screenshot Shortcut** (ADR 0004 — built on the `ShortcutStore`
/// seam, the `CleanStyleLive` pattern). It loads the stored combo at launch, falling back to
/// `.captureDefault` (Cmd+Shift+1) when nothing usable is stored, persists every new one, and
/// publishes it on `changes`. The coordinator creates the single instance, subscribes the hotkey
/// monitor's `update(to:)` to `changes`, and hands the instance to Settings — so a changed shortcut
/// takes effect immediately and survives relaunch, with no other copy to fall out of step. It also
/// carries the "recording in progress" flag beside the shortcut, published as `hotkey`, which the
/// coordinator maps onto the monitor so the hotkey is off while the Shortcut Recorder listens.
@MainActor
final class ScreenshotShortcutPreference: ScreenshotShortcutService {
    private let store: ShortcutStore
    private let subject: CurrentValueSubject<State, Never>

    /// The shortcut and the recording flag together, so one change publishes one consistent pair.
    private struct State: Equatable {
        var shortcut: Shortcut
        var isRecording = false

        var hotkey: HotkeyBinding { isRecording ? .suspended : .bound(shortcut) }
    }

    init(store: ShortcutStore) {
        self.store = store
        self.subject = CurrentValueSubject(State(shortcut: store.load() ?? .captureDefault))
    }

    var shortcut: Shortcut { subject.value.shortcut }

    /// The current shortcut on subscription, then every change.
    var changes: AnyPublisher<Shortcut, Never> {
        subject.map(\.shortcut).removeDuplicates().eraseToAnyPublisher()
    }

    /// What the global hotkey should do: the current binding on subscription, then every change.
    /// A combo set while recording surfaces only when the recording ends.
    var hotkey: AnyPublisher<HotkeyBinding, Never> {
        subject.map(\.hotkey).removeDuplicates().eraseToAnyPublisher()
    }

    func set(_ shortcut: Shortcut) {
        store.save(shortcut)
        subject.value.shortcut = shortcut
    }

    func setRecording(_ isRecording: Bool) {
        subject.value.isRecording = isRecording
    }
}
