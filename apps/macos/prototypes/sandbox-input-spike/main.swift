// PROTOTYPE — throwaway spike for "Prototype · Sandboxed hotkey and input spike" (#115).
// Not production code. Lives on branch prototype/sandbox-input-spike only; never merged.
//
// Answers, inside an App Sandbox build:
//   Q1  Do Carbon RegisterEventHotKey hotkeys (⌘⇧1, ⌘⇧2, ⌘⇧R) fire, and is the key consumed?
//   Q2  Do ⌘⇧3/4/5 reach a Carbon hotkey once the system screenshot bindings are off?
//   Q4  Does SCContentSharingPicker capture without the Screen Recording (TCC) prompt?
//       (Control: the normal SCShareableContent path, which does need TCC.)

import AppKit
import Carbon.HIToolbox
import ScreenCaptureKit

// MARK: - Log (the surfaced state)

@MainActor final class Log {
    static let shared = Log()
    var textView: NSTextView?
    private(set) var lines: [String] = []

    func add(_ s: String) {
        let f = DateFormatter(); f.dateFormat = "HH:mm:ss.SSS"
        let line = "[\(f.string(from: Date()))] \(s)"
        lines.append(line)
        print(line); fflush(stdout)
        textView?.string = lines.joined(separator: "\n")
        textView?.scrollToEndOfDocument(nil)
    }
}

@MainActor func log(_ s: String) { Log.shared.add(s) }

// MARK: - Q1/Q2 Carbon hotkeys

struct HK { let id: UInt32; let name: String; let keyCode: Int; let mods: Int }

let cmdShift = cmdKey | shiftKey
let hotkeys: [HK] = [
    HK(id: 1, name: "⌘⇧1 area", keyCode: kVK_ANSI_1, mods: cmdShift),
    HK(id: 2, name: "⌘⇧2 full", keyCode: kVK_ANSI_2, mods: cmdShift),
    HK(id: 3, name: "⌘⇧R repeat", keyCode: kVK_ANSI_R, mods: cmdShift),
    // Consumption probe: Finder uses ⌘⇧N for New Folder. If Finder makes no folder → consumed.
    HK(id: 4, name: "⌘⇧N consumption probe", keyCode: kVK_ANSI_N, mods: cmdShift),
    HK(id: 13, name: "⌘⇧3 system-swap", keyCode: kVK_ANSI_3, mods: cmdShift),
    HK(id: 14, name: "⌘⇧4 system-swap", keyCode: kVK_ANSI_4, mods: cmdShift),
    HK(id: 15, name: "⌘⇧5 system-swap", keyCode: kVK_ANSI_5, mods: cmdShift),
]

var hotKeyRefs: [UInt32: EventHotKeyRef] = [:]
let signature: OSType = 0x5A4E594B // 'ZNYK'

@MainActor func installHotkeyHandler() {
    var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
    let status = InstallEventHandler(GetApplicationEventTarget(), { _, event, _ -> OSStatus in
        var hkID = EventHotKeyID()
        GetEventParameter(event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID),
                          nil, MemoryLayout<EventHotKeyID>.size, nil, &hkID)
        let id = hkID.id
        MainActor.assumeIsolated {
            let name = hotkeys.first { $0.id == id }?.name ?? "?"
            let front = NSWorkspace.shared.frontmostApplication?.localizedName ?? "?"
            log("🔥 FIRED \(name) — frontmost app: \(front)")
        }
        return noErr
    }, 1, &spec, nil, nil)
    log("InstallEventHandler → \(status == noErr ? "noErr" : "OSStatus \(status)")")
}

@MainActor func registerHotkeys() {
    for hk in hotkeys where hotKeyRefs[hk.id] == nil {
        var ref: EventHotKeyRef?
        let status = RegisterEventHotKey(UInt32(hk.keyCode), UInt32(hk.mods),
                                         EventHotKeyID(signature: signature, id: hk.id),
                                         GetApplicationEventTarget(), 0, &ref)
        if status == noErr, let ref { hotKeyRefs[hk.id] = ref }
        let note = status == OSStatus(eventHotKeyExistsErr) ? " (eventHotKeyExistsErr: taken by system/another app)" : ""
        log("Register \(hk.name) → \(status == noErr ? "OK" : "OSStatus \(status)\(note)")")
    }
}

@MainActor func unregisterHotkeys() {
    for (_, ref) in hotKeyRefs { UnregisterEventHotKey(ref) }
    hotKeyRefs.removeAll()
    log("All hotkeys unregistered")
}

// MARK: - Q4 Screen capture

@MainActor final class PickerObserver: NSObject, SCContentSharingPickerObserver {
    nonisolated func contentSharingPicker(_ picker: SCContentSharingPicker, didCancelFor stream: SCStream?) {
        Task { @MainActor in log("Picker: cancelled") }
    }
    nonisolated func contentSharingPicker(_ picker: SCContentSharingPicker, didUpdateWith filter: SCContentFilter, for stream: SCStream?) {
        Task { @MainActor in
            log("Picker: got filter (rect \(NSStringFromRect(filter.contentRect))) — capturing…")
            await captureAndSave(filter: filter, label: "picker")
            picker.isActive = false
        }
    }
    nonisolated func contentSharingPickerStartDidFailWithError(_ error: Error) {
        Task { @MainActor in log("Picker: start failed — \(error)") }
    }
}

nonisolated(unsafe) let pickerObserver = MainActor.assumeIsolated { PickerObserver() }

@MainActor func logTCC(_ when: String) {
    log("CGPreflightScreenCaptureAccess (\(when)) → \(CGPreflightScreenCaptureAccess())")
}

@MainActor func capturePicker() {
    logTCC("before picker")
    let picker = SCContentSharingPicker.shared
    var cfg = SCContentSharingPickerConfiguration()
    cfg.allowedPickerModes = [.singleDisplay, .singleWindow]
    picker.defaultConfiguration = cfg
    picker.add(pickerObserver)
    picker.isActive = true
    picker.present()
    log("Picker: presented. Choose a display or window. WATCH: did a Screen Recording prompt appear?")
}

@MainActor func captureTCCPath() {
    logTCC("before SCShareableContent")
    Task { @MainActor in
        do {
            let content = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: true)
            guard let display = content.displays.first else { log("TCC path: no displays"); return }
            log("TCC path: SCShareableContent OK, \(content.displays.count) displays, \(content.windows.count) windows")
            await captureAndSave(filter: SCContentFilter(display: display, excludingWindows: []), label: "tcc")
        } catch {
            log("TCC path: SCShareableContent failed — \(error.localizedDescription)")
        }
    }
}

@MainActor func captureAndSave(filter: SCContentFilter, label: String) async {
    let cfg = SCStreamConfiguration()
    cfg.width = Int(filter.contentRect.width * CGFloat(filter.pointPixelScale))
    cfg.height = Int(filter.contentRect.height * CGFloat(filter.pointPixelScale))
    do {
        let img = try await SCScreenshotManager.captureImage(contentFilter: filter, configuration: cfg)
        // Sandbox: write inside our container.
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("spike-\(label)-\(Int(Date().timeIntervalSince1970)).png")
        let rep = NSBitmapImageRep(cgImage: img)
        try rep.representation(using: .png, properties: [:])?.write(to: url)
        log("✅ \(label) capture \(img.width)×\(img.height) → \(url.path)")
        // A black/blank frame would mean capture "succeeded" but was blocked. Sample a few pixels.
        log("   non-black pixel sample: \(looksNonBlack(img) ? "YES (real content)" : "NO (all black — blocked?)")")
    } catch {
        log("❌ \(label) capture failed — \(error.localizedDescription)")
    }
    logTCC("after \(label) capture")
}

func looksNonBlack(_ img: CGImage) -> Bool {
    guard let data = img.dataProvider?.data, let p = CFDataGetBytePtr(data) else { return false }
    let n = CFDataGetLength(data)
    var i = 0
    while i < n { if p[i] > 8 { return true }; i += max(1, n / 997) }
    return false
}

// MARK: - Window

@MainActor final class AppDelegate: NSObject, NSApplicationDelegate {
    var window: NSWindow!

    func applicationDidFinishLaunching(_ n: Notification) {
        window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 760, height: 520),
                          styleMask: [.titled, .closable, .resizable, .miniaturizable], backing: .buffered, defer: false)
        window.title = "PROTOTYPE · Sandbox Input Spike (#115)"
        window.center()

        let scroll = NSTextView.scrollableTextView()
        let tv = scroll.documentView as! NSTextView
        tv.isEditable = false
        tv.font = .monospacedSystemFont(ofSize: 11, weight: .regular)
        Log.shared.textView = tv

        func button(_ t: String, _ a: Selector) -> NSButton { NSButton(title: t, target: self, action: a) }
        let buttons = NSStackView(views: [
            button("Re-register hotkeys", #selector(reRegister)),
            button("Unregister all", #selector(unregister)),
            button("Capture: Picker (Q4)", #selector(picker)),
            button("Capture: TCC path (control)", #selector(tcc)),
            button("Copy log", #selector(copyLog)),
        ])
        let stack = NSStackView(views: [buttons, scroll])
        stack.orientation = .vertical
        stack.edgeInsets = NSEdgeInsets(top: 10, left: 10, bottom: 10, right: 10)
        window.contentView = stack
        window.makeKeyAndOrderFront(nil)
        NSApp.activate()

        let sandboxed = ProcessInfo.processInfo.environment["APP_SANDBOX_CONTAINER_ID"] != nil
        log("macOS \(ProcessInfo.processInfo.operatingSystemVersionString) — sandboxed: \(sandboxed ? "YES" : "NO ⚠️")")
        log("AXIsProcessTrusted (Accessibility) → \(AXIsProcessTrusted()) — expect false; hotkeys must work anyway")
        logTCC("launch")
        installHotkeyHandler()
        registerHotkeys()
        log("Now switch to Finder/TextEdit and press the hotkeys. See README for the checklist.")
    }

    @objc func reRegister() { registerHotkeys() }
    @objc func unregister() { unregisterHotkeys() }
    @objc func picker() { capturePicker() }
    @objc func tcc() { captureTCCPath() }
    @objc func copyLog() {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(Log.shared.lines.joined(separator: "\n"), forType: .string)
        log("(log copied to clipboard)")
    }
    func applicationShouldTerminateAfterLastWindowClosed(_ s: NSApplication) -> Bool { true }
}

MainActor.assumeIsolated {
    let app = NSApplication.shared
    let delegate = AppDelegate()
    app.delegate = delegate
    app.setActivationPolicy(.regular)
    withExtendedLifetime(delegate) { app.run() }
}
