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
}

/// The one owner of the current **Screenshot Shortcut** (ADR 0004 — built on the `ShortcutStore`
/// seam, the `CleanStyleLive` pattern). It loads the stored combo at launch, falling back to
/// `.captureDefault` (Cmd+Shift+1) when nothing usable is stored, persists every new one, and
/// publishes it on `changes`. The coordinator creates the single instance, subscribes the hotkey
/// monitor's `update(to:)` to `changes`, and hands the instance to Settings — so a changed shortcut
/// takes effect immediately and survives relaunch, with no other copy to fall out of step.
@MainActor
final class ScreenshotShortcutPreference: ScreenshotShortcutService {
    private let store: ShortcutStore
    private let subject: CurrentValueSubject<Shortcut, Never>

    init(store: ShortcutStore) {
        self.store = store
        self.subject = CurrentValueSubject(store.load() ?? .captureDefault)
    }

    var shortcut: Shortcut { subject.value }

    /// The current shortcut on subscription, then every change.
    var changes: AnyPublisher<Shortcut, Never> { subject.eraseToAnyPublisher() }

    func set(_ shortcut: Shortcut) {
        store.save(shortcut)
        subject.send(shortcut)
    }
}
