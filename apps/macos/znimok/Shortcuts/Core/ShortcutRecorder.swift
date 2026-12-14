import Foundation

/// The **Shortcut Recorder** rules as a pure state machine (ADR 0004): one `Input` in, the next state,
/// an optional `Shortcut` to commit and whether the event is swallowed out. No `NSEvent` and no
/// window, so every rule is unit-tested; the Settings view model is a thin adapter that turns its
/// local event monitor's events into inputs and applies the `Output`. Which combos are accepted,
/// hinted or warned about is `ShortcutValidation`'s verdict; this type owns the flow around it and
/// the user-facing hint and warning strings.
///
/// Rules:
/// - Clicking the chip starts recording, or cancels a recording in progress.
/// - Escape (key code `0x35`, with any modifiers) cancels.
/// - Any mouse down while recording cancels and is swallowed, so it only cancels.
/// - A press without a qualifying modifier keeps recording and shows the hint.
/// - A valid combo commits. A reserved combo also commits, with the warning (ADR 0018).
/// - Reset stops any recording and commits ⌘⇧1 (`Shortcut.captureDefault`).
/// - Closing the Settings window cancels.
/// - The Settings window losing focus (⌘Tab, a click in another app) cancels, like a click away.
///
/// Cancelling keeps the previous shortcut and clears the hint. The warning belongs to the committed
/// shortcut, so it survives a cancel and is replaced on the next commit.
struct ShortcutRecorder: Equatable {
    /// True while the recorder is listening for the next key press.
    private(set) var isRecording = false

    /// Inline hint shown while recording after a press lacked a qualifying modifier, else `nil`.
    private(set) var hint: String?

    /// Non-blocking warning for a committed combo macOS also uses (`.reserved`), else `nil`.
    private(set) var warning: String?

    /// What happened, in the recorder's terms. The adapter maps raw events to these.
    enum Input: Equatable {
        /// The shortcut chip was clicked.
        case chipClicked
        /// A key went down. `modifiers` are already reduced to ⌘⇧⌥⌃ (`init(rawFlags:)`).
        case keyDown(keyCode: UInt16, modifiers: ShortcutModifiers)
        /// A mouse button went down anywhere in the app's windows.
        case clickElsewhere
        /// The Reset button was pressed.
        case reset
        /// The Settings window is closing.
        case windowClosed
        /// The Settings window resigned key: ⌘Tab, or a click in another app's window.
        case focusLost
    }

    /// The result of one input.
    struct Output: Equatable {
        /// The recorder's state after the input.
        let next: ShortcutRecorder
        /// The shortcut to make current, if this input committed one.
        let commit: Shortcut?
        /// Whether the triggering event must be consumed so it never reaches the app.
        let swallowed: Bool
    }

    /// Hardware key code for Escape, which always cancels.
    private static let escapeKeyCode: UInt16 = 0x35

    /// The hint shown while recording when the press lacked ⌘, ⌃ or ⌥.
    static let needsModifierHint = "Add ⌘, ⌃, or ⌥"

    /// The warning shown after committing `shortcut`, which macOS uses for `name`.
    static func reservedWarning(for shortcut: Shortcut, name: String) -> String {
        "\(shortcut.glyphs) is also used by \(name)."
    }

    /// Apply one input and return the next state, any shortcut to commit, and whether to swallow.
    func handle(_ input: Input) -> Output {
        var next = self
        switch input {
        case .chipClicked:
            if isRecording {
                next.stop()
            } else {
                next.isRecording = true
                next.hint = nil
            }
            return Output(next: next, commit: nil, swallowed: false)

        case .clickElsewhere:
            guard isRecording else { return passThrough }
            next.stop()
            return Output(next: next, commit: nil, swallowed: true)

        case .keyDown(let keyCode, let modifiers):
            guard isRecording else { return passThrough }
            if keyCode == Self.escapeKeyCode {
                next.stop()
                return Output(next: next, commit: nil, swallowed: true)
            }
            let shortcut = Shortcut(keyCode: keyCode, modifiers: modifiers)
            switch ShortcutValidation.validate(keyCode: keyCode, modifiers: modifiers) {
            case .needsModifier:
                next.hint = Self.needsModifierHint
                return Output(next: next, commit: nil, swallowed: true)
            case .valid:
                return next.committing(shortcut, warning: nil, swallowed: true)
            case .reserved(let name):
                let warning = Self.reservedWarning(for: shortcut, name: name)
                return next.committing(shortcut, warning: warning, swallowed: true)
            }

        case .reset:
            return next.committing(.captureDefault, warning: nil, swallowed: false)

        case .windowClosed, .focusLost:
            next.stop()
            return Output(next: next, commit: nil, swallowed: false)
        }
    }

    /// No change, nothing committed, the event goes on to the app.
    private var passThrough: Output {
        Output(next: self, commit: nil, swallowed: false)
    }

    /// Stop recording and commit `shortcut`, replacing the warning.
    private func committing(_ shortcut: Shortcut, warning: String?, swallowed: Bool) -> Output {
        var next = self
        next.stop()
        next.warning = warning
        return Output(next: next, commit: shortcut, swallowed: swallowed)
    }

    /// Leave recording mode, keeping the warning of the shortcut in effect.
    private mutating func stop() {
        isRecording = false
        hint = nil
    }
}
