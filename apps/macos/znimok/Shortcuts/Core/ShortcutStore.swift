import Foundation

/// Persistence seam for the current **Screenshot Shortcut** (ADR 0004): load the stored combo at
/// launch, save a new one when the Shortcut Recorder commits (Slice 2). Expressed as a protocol so
/// the composition root owns the wiring and the feature depends only on `Core`; `ShortcutStoreLive`
/// is the `UserDefaults` implementation. `load()` returns `nil` when nothing is stored so the
/// `ScreenshotShortcutPreference` falls back to `.captureDefault` (Cmd+Shift+1).
protocol ShortcutStore {
    /// The persisted shortcut, or `nil` when none has been saved yet.
    func load() -> Shortcut?
    /// Persist the shortcut so it survives across launches.
    func save(_ shortcut: Shortcut)
}
