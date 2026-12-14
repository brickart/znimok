import Combine
import Foundation

/// What the app needs from the current **Screenshot Shortcut**: Settings reads it, replaces it
/// when the **Shortcut Recorder** commits (or Reset returns to Cmd+Shift+1) and raises the
/// recording flag; the coordinator maps `hotkey` onto the global hotkey monitor. Neither keeps a
/// copy of its own; `ScreenshotShortcutPreference` is the one implementation. Tests and previews
/// can substitute a stub.
@MainActor
protocol ScreenshotShortcutService: AnyObject {
    /// The Screenshot Shortcut in effect right now.
    var shortcut: Shortcut { get }
    /// The current Screenshot Shortcut on subscription, then every change; the recording flag
    /// never republishes it. For observers that care only about the combo itself (the global
    /// hotkey follows `hotkey` instead).
    var changes: AnyPublisher<Shortcut, Never> { get }
    /// What the global hotkey should do: the current binding on subscription, then every change.
    /// A combo set while recording surfaces only when the recording ends.
    var hotkey: AnyPublisher<HotkeyBinding, Never> { get }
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
    /// Keep the monitor in the state each binding asks for, until the returned subscription is
    /// cancelled. `.suspended` suspends; `.bound` rebinds, then resumes, so the hotkey comes back
    /// on already bound to the current combo. The rebind happens only when the combo differs from
    /// the last one bound (rebinding recreates the event tap), so a recording that ends with the
    /// combo unchanged just resumes. Never calls `start`: a monitor that never started stays off,
    /// and its suspend/resume are no-ops.
    func follow(_ bindings: AnyPublisher<HotkeyBinding, Never>) -> AnyCancellable {
        var lastBound: Shortcut?
        return bindings.sink { [weak self] binding in
            guard let self else { return }
            switch binding {
            case .suspended:
                suspend()
            case .bound(let shortcut):
                if shortcut != lastBound {
                    update(to: shortcut)
                    lastBound = shortcut
                }
                resume()
            }
        }
    }
}

/// The one owner of the current **Screenshot Shortcut** (ADR 0004 — built on the `ShortcutStore`
/// seam, the `CleanStyleLive` pattern). It loads the stored combo at launch, falling back to
/// `.captureDefault` (Cmd+Shift+1) when nothing usable is stored, persists every new one, and
/// publishes it on `changes`. It also carries the "recording in progress" flag beside the shortcut;
/// the two together are published as `hotkey`. The coordinator creates the single instance, has
/// the hotkey monitor `follow` its `hotkey` binding, and hands the instance to Settings — so a
/// changed shortcut takes effect immediately and survives relaunch, with no other copy to fall out
/// of step, and the hotkey is off while the Shortcut Recorder listens.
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

    var changes: AnyPublisher<Shortcut, Never> {
        subject.map(\.shortcut).removeDuplicates().eraseToAnyPublisher()
    }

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
