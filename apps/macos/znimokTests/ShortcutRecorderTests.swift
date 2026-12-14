import XCTest

/// Unit tests for the pure **Shortcut Recorder** state machine (`Shortcuts/Core`, ADR 0004): an input
/// (chip clicked, key down, click elsewhere, Reset, window closed, focus lost) in; the next state, an optional
/// shortcut to commit, and whether the event is swallowed out. No `NSEvent`, no Settings window.
final class ShortcutRecorderTests: XCTestCase {

    private let idle = ShortcutRecorder()
    private var recording: ShortcutRecorder { idle.handle(.chipClicked).next }

    // MARK: Chip clicked

    func testClickingTheChipStartsRecording() {
        let output = idle.handle(.chipClicked)
        XCTAssertTrue(output.next.isRecording)
        XCTAssertNil(output.next.hint)
        XCTAssertNil(output.commit)
    }

    func testClickingTheChipWhileRecordingCancels() {
        let output = recording.handle(.chipClicked)
        XCTAssertFalse(output.next.isRecording)
        XCTAssertNil(output.commit)
    }

    // MARK: Cancel — Escape, click elsewhere, window closed, focus lost

    func testEscapeCancelsAndIsSwallowed() {
        let output = recording.handle(.keyDown(keyCode: 0x35, modifiers: []))
        XCTAssertFalse(output.next.isRecording)
        XCTAssertNil(output.commit)
        XCTAssertTrue(output.swallowed)
    }

    func testEscapeCancelsWhateverModifiersAreHeld() {
        // ⌘⎋ would otherwise be a valid combo; Escape always means cancel.
        let output = recording.handle(.keyDown(keyCode: 0x35, modifiers: [.command, .shift]))
        XCTAssertFalse(output.next.isRecording)
        XCTAssertNil(output.commit)
        XCTAssertTrue(output.swallowed)
    }

    func testCancelClearsTheHint() {
        let hinted = recording.handle(.keyDown(keyCode: 0x12, modifiers: [])).next
        XCTAssertNil(hinted.handle(.keyDown(keyCode: 0x35, modifiers: [])).next.hint)
    }

    func testClickElsewhereWhileRecordingCancelsAndIsSwallowed() {
        let output = recording.handle(.clickElsewhere)
        XCTAssertFalse(output.next.isRecording)
        XCTAssertNil(output.commit)
        XCTAssertTrue(output.swallowed)
    }

    func testClickWhileIdlePassesThrough() {
        let output = idle.handle(.clickElsewhere)
        XCTAssertEqual(output.next, idle)
        XCTAssertFalse(output.swallowed)
    }

    func testKeyDownWhileIdlePassesThrough() {
        let output = idle.handle(.keyDown(keyCode: 0x12, modifiers: [.command]))
        XCTAssertEqual(output.next, idle)
        XCTAssertNil(output.commit)
        XCTAssertFalse(output.swallowed)
    }

    func testClosingTheWindowCancels() {
        let output = recording.handle(.windowClosed)
        XCTAssertFalse(output.next.isRecording)
        XCTAssertNil(output.commit)
    }

    func testLosingFocusWhileRecordingCancels() {
        // ⌘Tab or a click in another app's window: the chip must not stay on "Press a shortcut…".
        let hinted = recording.handle(.keyDown(keyCode: 0x12, modifiers: [])).next
        let output = hinted.handle(.focusLost)
        XCTAssertFalse(output.next.isRecording)
        XCTAssertNil(output.next.hint)
        XCTAssertNil(output.commit)
        XCTAssertFalse(output.swallowed)
    }

    func testLosingFocusWhileIdleIsANoOp() {
        // Idle after committing ⌘⇧3: nothing to cancel, nothing changes.
        let committed = recording.handle(.keyDown(keyCode: 0x14, modifiers: [.command, .shift])).next
        let output = committed.handle(.focusLost)
        XCTAssertEqual(output.next, committed)
        XCTAssertNil(output.commit)
        XCTAssertFalse(output.swallowed)
    }

    // MARK: Key down — the ShortcutValidation verdict

    func testPressWithoutAQualifyingModifierKeepsRecordingWithTheHint() {
        let output = recording.handle(.keyDown(keyCode: 0x12, modifiers: [.shift]))
        XCTAssertTrue(output.next.isRecording)
        XCTAssertEqual(output.next.hint, "Add ⌘, ⌃, or ⌥")
        XCTAssertNil(output.commit)
        XCTAssertTrue(output.swallowed)
    }

    func testValidComboCommitsAndStopsRecording() {
        let output = recording.handle(.keyDown(keyCode: 0x26, modifiers: [.command, .option]))
        XCTAssertEqual(output.commit, Shortcut(keyCode: 0x26, modifiers: [.command, .option]))
        XCTAssertFalse(output.next.isRecording)
        XCTAssertNil(output.next.hint)
        XCTAssertTrue(output.swallowed)
    }

    func testValidComboAfterTheHintClearsIt() {
        let hinted = recording.handle(.keyDown(keyCode: 0x12, modifiers: [])).next
        let output = hinted.handle(.keyDown(keyCode: 0x12, modifiers: [.control]))
        XCTAssertEqual(output.commit, Shortcut(keyCode: 0x12, modifiers: [.control]))
        XCTAssertNil(output.next.hint)
    }

    func testReservedComboStillCommits() {
        // ⌘⇧4 — key code 0x15 — is macOS's own area screenshot. Warned about, never blocked.
        let output = recording.handle(.keyDown(keyCode: 0x15, modifiers: [.command, .shift]))
        XCTAssertEqual(output.commit, Shortcut(keyCode: 0x15, modifiers: [.command, .shift]))
        XCTAssertFalse(output.next.isRecording)
        XCTAssertTrue(output.swallowed)
    }

    func testCapsLockFnAndNumericPadNeverReachARecordedCombo() {
        // ⌘⇧1 pressed with Caps Lock on, Fn and the numeric-pad flag set.
        let noisy = ShortcutModifiers(rawFlags: (1 << 20) | (1 << 17) | (1 << 16) | (1 << 23) | (1 << 21))
        let output = recording.handle(.keyDown(keyCode: 0x12, modifiers: noisy))
        XCTAssertEqual(output.commit, Shortcut(keyCode: 0x12, modifiers: [.command, .shift]))
    }

    // MARK: Reset

    func testResetWhileRecordingStopsAndAppliesTheDefault() {
        let output = recording.handle(.reset)
        XCTAssertFalse(output.next.isRecording)
        XCTAssertEqual(output.commit, Shortcut(keyCode: 0x12, modifiers: [.command, .shift]))
    }

    func testResetWhileIdleAppliesTheDefault() {
        let output = idle.handle(.reset)
        XCTAssertFalse(output.next.isRecording)
        XCTAssertEqual(output.commit, Shortcut(keyCode: 0x12, modifiers: [.command, .shift]))
    }

    // MARK: Reserved-combo warning, derived from the bound shortcut

    func testReservedShortcutDerivesTheWarning() {
        let bound = Shortcut(keyCode: 0x15, modifiers: [.command, .shift])
        XCTAssertEqual(ShortcutRecorder.warning(for: bound),
                       "⌘⇧4 is also used by macOS screenshot of a selected area.")
    }

    func testDefaultShortcutHasNoWarning() {
        XCTAssertNil(ShortcutRecorder.warning(for: .captureDefault))
    }

    func testNonReservedShortcutHasNoWarning() {
        XCTAssertNil(ShortcutRecorder.warning(for: Shortcut(keyCode: 0x26, modifiers: [.command, .option])))
    }

    func testReservedKeyWithExtraModifierHasNoWarning() {
        // ⌘⇧⌃4 is a different, unclaimed combo.
        XCTAssertNil(ShortcutRecorder.warning(for: Shortcut(keyCode: 0x15, modifiers: [.command, .shift, .control])))
    }
}
