// PROTOTYPE — throwaway, for "Prototype · Onboarding window" (#124). Never merged.
// The real, sandboxed plumbing behind every variant: TCC, the relaunch probe, the in-code
// relaunch, Carbon hotkeys for the Shortcut Choice, CopySymbolicHotKeys live rows, step resume.

import AppKit
import Carbon.HIToolbox
import ScreenCaptureKit
import SwiftUI

// MARK: - Log (the surfaced state)

@MainActor final class Log: ObservableObject {
    static let shared = Log()
    @Published private(set) var lines: [String] = []
    func add(_ s: String) {
        let f = DateFormatter(); f.dateFormat = "HH:mm:ss"
        let line = "[\(f.string(from: Date()))] \(s)"
        lines.append(line); print(line); fflush(stdout)
    }
}
@MainActor func log(_ s: String) { Log.shared.add(s) }

// MARK: - Steps, choices, shortcuts

enum Step: Int, CaseIterable, Codable {
    case welcome, screenRecording, shortcutChoice, keyTest, ready
    var title: String {
        switch self {
        case .welcome: "Welcome"
        case .screenRecording: "Screen Recording"
        case .shortcutChoice: "Shortcuts"
        case .keyTest: "Key Test"
        case .ready: "Ready"
        }
    }
}

enum Choice: String, CaseIterable, Codable { case replace, alternative, custom }

struct Combo: Equatable, Codable {
    var keyCode: Int
    var mods: Int // Carbon modifier flags (cmdKey | shiftKey …)
    var keyLabel: String
    var capLabels: [String] {
        var c: [String] = []
        if mods & controlKey != 0 { c.append("⌃") }
        if mods & optionKey != 0 { c.append("⌥") }
        if mods & shiftKey != 0 { c.append("⇧") }
        if mods & cmdKey != 0 { c.append("⌘") }
        return c + [keyLabel]
    }
    var display: String { capLabels.joined() }
}

enum Action: String, CaseIterable, Codable {
    case area, full
    var name: String { self == .area ? "Capture area" : "Capture full screen" }
    var hotkeyID: UInt32 { self == .area ? 1 : 2 }
}

let cmdShift = cmdKey | shiftKey
let replaceSet: [Action: Combo] = [.area: Combo(keyCode: kVK_ANSI_4, mods: cmdShift, keyLabel: "4"),
                                   .full: Combo(keyCode: kVK_ANSI_3, mods: cmdShift, keyLabel: "3")]
let alternativeSet: [Action: Combo] = [.area: Combo(keyCode: kVK_ANSI_1, mods: cmdShift, keyLabel: "1"),
                                       .full: Combo(keyCode: kVK_ANSI_2, mods: cmdShift, keyLabel: "2")]

/// The system screenshot shortcuts the live rows watch (⌃ copy variants stay with macOS).
struct SystemShortcut: Identifiable {
    let id: String; let name: String; let combo: Combo
}
let watchedSystem: [SystemShortcut] = [
    SystemShortcut(id: "full", name: "Save picture of screen as a file", combo: replaceSet[.full]!),
    SystemShortcut(id: "area", name: "Save picture of selected area as a file", combo: replaceSet[.area]!),
    SystemShortcut(id: "toolbar", name: "Screenshot and recording options", combo: Combo(keyCode: kVK_ANSI_5, mods: cmdShift, keyLabel: "5")),
]

// MARK: - Model

@MainActor final class Onboarding: ObservableObject {
    static let shared = Onboarding()

    // Persisted on purpose: resume-after-relaunch is one of the things under test.
    private let d = UserDefaults.standard
    @Published var step: Step = .welcome { didSet { d.set(step.rawValue, forKey: "PROTOTYPE.step"); log("step → \(step.title) (saved)") } }
    @Published var choice: Choice = .replace { didSet { d.set(choice.rawValue, forKey: "PROTOTYPE.choice"); applyChoice() } }
    @Published var custom: [Action: Combo] = alternativeSet
    @Published var variant: String = "D" { didSet { d.set(variant, forKey: "PROTOTYPE.variant") } }

    // Live state
    @Published var screenGranted = false
    @Published var requestedOnce = false
    @Published var needsRelaunch = false        // granted on disk, this process is stale
    @Published var probeNote = "not run"
    @Published var systemOn: [String: Bool] = [:] // SystemShortcut.id → enabled
    @Published var symbolicReadable = true
    @Published var registered: [Action: String] = [:] // result text
    @Published var heldMods: Int = 0
    @Published var firing: Set<Action> = []
    @Published var tested: Set<Action> = []
    @Published var recording: Action? = nil
    @Published var reduceMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
    @Published var showLog = false

    var active: [Action: Combo] {
        switch choice { case .replace: replaceSet; case .alternative: alternativeSet; case .custom: custom }
    }

    private var timer: Timer?
    private var flagsMonitor: Any?
    private var recorderMonitor: Any?
    private var hotKeyRefs: [UInt32: EventHotKeyRef] = [:]

    func boot() {
        let sandboxed = ProcessInfo.processInfo.environment["APP_SANDBOX_CONTAINER_ID"] != nil
        log("macOS \(ProcessInfo.processInfo.operatingSystemVersionString) — sandboxed: \(sandboxed ? "YES" : "NO ⚠️")")
        log("pid \(getpid()) — bundle \(Bundle.main.bundleURL.path)")
        if let raw = d.object(forKey: "PROTOTYPE.step") as? Int, let s = Step(rawValue: raw) {
            step = s; log("RESUMED at saved step: \(s.title)")
        } else { log("fresh start (no saved step)") }
        if let c = d.string(forKey: "PROTOTYPE.choice").flatMap(Choice.init) { choice = c }
        if let v = d.string(forKey: "PROTOTYPE.variant"), variants.contains(where: { $0.key == v }) { variant = v }
        installHotkeyHandler()
        applyChoice()
        flagsMonitor = NSEvent.addLocalMonitorForEvents(matching: .flagsChanged) { [weak self] e in
            self?.heldMods = Self.carbonMods(e.modifierFlags); return e
        }
        refresh()
        timer = Timer.scheduledTimer(withTimeInterval: 1.5, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.refresh() }
        }
        NotificationCenter.default.addObserver(forName: NSApplication.didBecomeActiveNotification, object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.refresh() }
        }
    }

    func reset() {
        for k in ["PROTOTYPE.step", "PROTOTYPE.choice"] { d.removeObject(forKey: k) }
        tested = []; requestedOnce = false
        step = .welcome; choice = .replace
        log("reset: saved step cleared")
    }

    // MARK: Screen Recording

    func refresh() {
        let g = CGPreflightScreenCaptureAccess()
        if g != screenGranted { log("CGPreflightScreenCaptureAccess → \(g)") }
        screenGranted = g
        reduceMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        readSymbolicHotKeys()
        if !g && requestedOnce { runChildProbe() }
    }

    /// The single Continue: the system prompt, then the pane. Nothing re-asks after that.
    func continueFromExplainer() {
        if screenGranted { step = .shortcutChoice; return }
        if !requestedOnce {
            requestedOnce = true
            let r = CGRequestScreenCaptureAccess()
            log("CGRequestScreenCaptureAccess → \(r)")
        }
        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture")!)
    }

    /// Q1: Snapzy-style probe. Re-run our own binary with a flag; a fresh process reads the new TCC
    /// state. Exit 0 → "granted on disk, needs relaunch". In the sandbox the child inherits the
    /// parent's sandbox (or fails to launch — that's what we're finding out).
    private var probing = false
    func runChildProbe() {
        guard !probing, let exe = Bundle.main.executableURL else { return }
        probing = true
        let p = Process()
        p.executableURL = exe
        p.arguments = ["--probe-screen-capture"]
        p.terminationHandler = { proc in
            let code = proc.terminationStatus, reason = proc.terminationReason
            Task { @MainActor in
                self.probing = false
                let note = "child exit \(code) (\(reason == .exit ? "exit" : "uncaught signal"))"
                if note != self.probeNote { log("Q1 child probe → \(note)") }
                self.probeNote = note
                let nr = (reason == .exit && code == 0) && !self.screenGranted
                if nr != self.needsRelaunch { log(nr ? "Q1 ⇒ granted on disk, this process is stale → show Quit & Reopen" : "Q1 ⇒ not granted yet") }
                self.needsRelaunch = nr
            }
        }
        do { try p.run() } catch {
            probing = false
            probeNote = "launch failed: \(error.localizedDescription)"
            log("Q1 child probe could not launch — \(error.localizedDescription)")
        }
    }

    /// Control for Q1: the probe the current app uses (a tiny real capture).
    func runCaptureProbe() {
        Task { @MainActor in
            do {
                let c = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: false)
                guard let disp = c.displays.first else { log("capture probe: no display"); return }
                let cfg = SCStreamConfiguration(); cfg.width = 2; cfg.height = 2
                _ = try await SCScreenshotManager.captureImage(contentFilter: SCContentFilter(display: disp, excludingWindows: []), configuration: cfg)
                log("capture probe (control) → succeeded")
            } catch { log("capture probe (control) → failed: \(error.localizedDescription)") }
        }
    }

    /// Q2: relaunch in code from the sandbox.
    func quitAndReopen() {
        log("Q2 Quit & Reopen: openApplication(createsNewApplicationInstance) then terminate…")
        let cfg = NSWorkspace.OpenConfiguration()
        cfg.createsNewApplicationInstance = true
        cfg.arguments = ["--relaunched-by-prototype"]
        NSWorkspace.shared.openApplication(at: Bundle.main.bundleURL, configuration: cfg) { app, err in
            DispatchQueue.main.async {
                if let err { log("Q2 ❌ openApplication failed: \(err.localizedDescription)"); return }
                log("Q2 new instance pid \(app?.processIdentifier ?? -1) — quitting this one")
                NSApp.terminate(nil)
            }
        }
    }

    // MARK: Live rows (CopySymbolicHotKeys)

    func readSymbolicHotKeys() {
        var arr: Unmanaged<CFArray>?
        let st = CopySymbolicHotKeys(&arr)
        guard st == noErr, let list = arr?.takeRetainedValue() as? [[String: Any]] else {
            if symbolicReadable { log("CopySymbolicHotKeys → OSStatus \(st) (can't read → don't nag)") }
            symbolicReadable = false; return
        }
        symbolicReadable = true
        var next: [String: Bool] = [:]
        for s in watchedSystem {
            next[s.id] = list.contains { e in
                let code = (e[kHISymbolicHotKeyCode as String] as? Int) ?? -1
                let mods = (e[kHISymbolicHotKeyModifiers as String] as? Int) ?? -1
                let on = (e[kHISymbolicHotKeyEnabled as String] as? Bool) ?? false
                return on && code == s.combo.keyCode && (mods & (cmdKey | shiftKey | optionKey | controlKey)) == s.combo.mods
            }
        }
        if next != systemOn { log("system shortcuts on: " + watchedSystem.map { "\($0.combo.display)=\(next[$0.id]! ? "ON" : "off")" }.joined(separator: " ")) }
        systemOn = next
    }

    func openKeyboardShortcuts() {
        let urls = ["x-apple.systempreferences:com.apple.Keyboard-Settings.extension?Screenshots",
                    "x-apple.systempreferences:com.apple.preference.keyboard?Shortcuts"]
        for s in urls where NSWorkspace.shared.open(URL(string: s)!) { log("opened \(s)"); return }
    }

    /// Does a system shortcut still own one of the chosen combos?
    func blockedBySystem(_ a: Action) -> Bool {
        guard let c = active[a] else { return false }
        return watchedSystem.contains { $0.combo == c && (systemOn[$0.id] ?? false) }
    }

    // MARK: Q3 Carbon registration

    private func installHotkeyHandler() {
        var specs = [EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed)),
                     EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyReleased))]
        InstallEventHandler(GetApplicationEventTarget(), { _, event, _ -> OSStatus in
            var hk = EventHotKeyID()
            GetEventParameter(event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID),
                              nil, MemoryLayout<EventHotKeyID>.size, nil, &hk)
            let pressed = GetEventKind(event) == UInt32(kEventHotKeyPressed)
            let id = hk.id
            MainActor.assumeIsolated { Onboarding.shared.hotkey(id: id, pressed: pressed) }
            return noErr
        }, 2, &specs, nil, nil)
    }

    func applyChoice() {
        for (_, r) in hotKeyRefs { UnregisterEventHotKey(r) }
        hotKeyRefs.removeAll()
        var res: [Action: String] = [:]
        for a in Action.allCases {
            guard let c = active[a] else { continue }
            var ref: EventHotKeyRef?
            let st = RegisterEventHotKey(UInt32(c.keyCode), UInt32(c.mods), EventHotKeyID(signature: 0x5A4E594B, id: a.hotkeyID),
                                         GetApplicationEventTarget(), 0, &ref)
            if st == noErr, let ref { hotKeyRefs[a.hotkeyID] = ref }
            res[a] = st == noErr ? "registered" : "OSStatus \(st)"
        }
        registered = res
        tested = []
        log("Q3 choice \(choice.rawValue): " + Action.allCases.map { "\(active[$0]!.display) \($0.rawValue) → \(res[$0]!)" }.joined(separator: ", "))
    }

    /// Key Test lights the keys; outside the Key Test step a real app would capture — here it only logs.
    func hotkey(id: UInt32, pressed: Bool) {
        guard let a = Action.allCases.first(where: { $0.hotkeyID == id }) else { return }
        if pressed {
            firing.insert(a)
            let front = NSWorkspace.shared.frontmostApplication?.localizedName ?? "?"
            log("Q3 🔥 \(active[a]!.display) (\(a.rawValue)) reached the app — frontmost: \(front)\(step == .keyTest ? " — Key Test, no capture" : "")")
            if step == .keyTest { withAnimation(.spring(duration: 0.35)) { _ = tested.insert(a) } }
        } else { firing.remove(a) }
    }

    // MARK: Custom recorder (bare-bones)

    func record(_ a: Action) {
        recording = a
        for (_, r) in hotKeyRefs { UnregisterEventHotKey(r) }; hotKeyRefs.removeAll()
        recorderMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] e in
            guard let self, let a = self.recording else { return e }
            if e.keyCode == UInt16(kVK_Escape) { self.stopRecording(); return nil }
            let m = Self.carbonMods(e.modifierFlags)
            guard m & (cmdKey | optionKey | controlKey) != 0 else { NSSound.beep(); return nil }
            let label = (e.charactersIgnoringModifiers ?? "?").uppercased()
            self.custom[a] = Combo(keyCode: Int(e.keyCode), mods: m, keyLabel: label)
            self.stopRecording(); return nil
        }
    }
    func stopRecording() {
        if let m = recorderMonitor { NSEvent.removeMonitor(m) }
        recorderMonitor = nil; recording = nil; applyChoice()
    }

    static func carbonMods(_ f: NSEvent.ModifierFlags) -> Int {
        var m = 0
        if f.contains(.command) { m |= cmdKey }; if f.contains(.shift) { m |= shiftKey }
        if f.contains(.option) { m |= optionKey }; if f.contains(.control) { m |= controlKey }
        return m
    }

    // MARK: Navigation

    var canContinue: Bool {
        switch step {
        case .screenRecording: srPhase == .explain || srPhase == .granted // Continue is the ask itself; no second ask
        case .keyTest: tested.count == Action.allCases.count
        default: true
        }
    }
    func next() {
        switch step {
        case .screenRecording: continueFromExplainer()
        case .ready: finish()
        default: if let n = Step(rawValue: step.rawValue + 1) { step = n }
        }
    }
    func back() { if let p = Step(rawValue: step.rawValue - 1) { step = p } }

    var onFinish: () -> Void = {}
    func finish() {
        // Snapzy lesson: never mark Onboarding complete while Screen Recording is missing.
        if screenGranted { d.removeObject(forKey: "PROTOTYPE.step"); log("finished — saved step cleared") }
        else { log("closed without Screen Recording — Onboarding NOT marked complete") }
        onFinish()
    }
}
