// PROTOTYPE — throwaway, for "Prototype · Onboarding window" (#124). Never merged.
// Three radically different Onboarding windows (A Sketchbook, B Native + doodle, C Stage) switched
// from a separate PROTOTYPE panel, on top of real sandboxed plumbing (see Model.swift).

import AppKit
import CoreGraphics
import SwiftUI

// Q1 child-probe entry point: a fresh process reads the current TCC state and exits.
if CommandLine.arguments.contains("--probe-screen-capture") {
    exit(CGPreflightScreenCaptureAccess() ? 0 : 1)
}

// Round 5: L won round 4 but is too close to Snapzy; N/O/P drop the split layout entirely.
let variants: [(key: String, name: String, size: CGSize)] = [
    ("L", "Round-4 pick (Snapzy-like)", CGSize(width: 1200, height: 770)),
    ("N", "Desktop: menu bar is the stepper", CGSize(width: 1200, height: 780)),
    ("O", "Canvas: steps are editor tools", CGSize(width: 1200, height: 800)),
    ("P", "Deck: open card + spines", CGSize(width: 1200, height: 760)),
]

struct OnboardingRoot: View {
    @ObservedObject var m = Onboarding.shared
    var body: some View {
        Group {
            switch m.variant {
            case "A": VariantA()
            case "B": VariantB()
            case "C": VariantC()
            case "E": VariantE()
            case "F": VariantF()
            case "G": VariantG()
            case "H": VariantH()
            case "I": VariantI()
            case "J": VariantJ()
            case "K": VariantK()
            case "L": VariantL()
            case "M": VariantM()
            case "N": VariantN()
            case "O": VariantO()
            case "P": VariantP()
            default: VariantD()
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .ignoresSafeArea()
    }
}

// MARK: - The PROTOTYPE panel: variant switcher + surfaced state (never part of the design)

struct PrototypePanel: View {
    @ObservedObject var m = Onboarding.shared
    @ObservedObject var logs = Log.shared
    var body: some View {
        VStack(spacing: 10) {
            HStack(spacing: 10) {
                Button { cycle(-1) } label: { Image(systemName: "chevron.left") }
                let v = variants.first { $0.key == m.variant }!
                Text("\(v.key) (\(v.name))").font(.system(size: 13, weight: .bold, design: .rounded)).frame(minWidth: 170)
                Button { cycle(1) } label: { Image(systemName: "chevron.right") }
            }
            Text("⌘[ / ⌘] cycle variants").font(.caption2).foregroundStyle(.secondary)
            Divider()
            Grid(alignment: .leading, verticalSpacing: 3) {
                stat("step", m.step.title)
                stat("Screen Recording", m.screenGranted ? "granted" : "not granted")
                stat("Q1 child probe", m.probeNote)
                stat("needs relaunch", m.needsRelaunch ? "YES" : "no")
                stat("Q3 choice", m.choice.rawValue)
                ForEach(Action.allCases, id: \.self) { a in stat("  \(m.active[a]!.display) \(a.rawValue)", m.registered[a] ?? "–") }
                stat("system ⇧⌘3/4/5", watchedSystem.map { (m.systemOn[$0.id] ?? false) ? "on" : "off" }.joined(separator: "/"))
                stat("Reduce Motion", m.reduceMotion ? "on" : "off")
            }.font(.system(size: 11, design: .monospaced))
            HStack {
                Button("Reset onboarding") { m.reset() }
                Button("Capture probe") { m.runCaptureProbe() }
                Button("Child probe") { m.runChildProbe() }
            }.controlSize(.small)
            HStack {
                Button("Quit & Reopen now (Q2)") { m.quitAndReopen() }
                Button("Copy log") {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(logs.lines.joined(separator: "\n"), forType: .string)
                }
            }.controlSize(.small)
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: 1) {
                        ForEach(Array(logs.lines.enumerated()), id: \.offset) { i, l in Text(l).id(i) }
                    }.font(.system(size: 10, design: .monospaced)).textSelection(.enabled).frame(maxWidth: .infinity, alignment: .leading)
                }
                .onChange(of: logs.lines.count) { _, n in proxy.scrollTo(n - 1) }
            }
            .frame(height: 220).padding(6).background(RoundedRectangle(cornerRadius: 6).fill(.black.opacity(0.06)))
        }
        .padding(14).frame(width: 380)
    }
    func stat(_ k: String, _ v: String) -> some View { GridRow { Text(k).foregroundStyle(.secondary); Text(v) } }
    func cycle(_ d: Int) { AppDelegate.shared.cycle(d) }
}

// MARK: - Menu bar pointer (Ready step): points at the real status item

@MainActor enum MenuBarPointer {
    static var panel: NSPanel?
    static func show() {
        guard let d = AppDelegate.shared, let button = d.statusItem?.button, let w = button.window else { return }
        let iconFrame = w.convertToScreen(button.convert(button.bounds, to: nil))
        panel?.close()
        let size = CGSize(width: 260, height: 150)
        let p = NSPanel(contentRect: NSRect(x: iconFrame.midX - size.width + 40, y: iconFrame.minY - size.height - 4, width: size.width, height: size.height),
                        styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        p.isOpaque = false; p.backgroundColor = .clear; p.level = .statusBar; p.hasShadow = false; p.ignoresMouseEvents = true
        let area = Onboarding.shared.active[.area]!.display
        p.contentView = NSHostingView(rootView:
            ZStack(alignment: .topTrailing) {
                RoughArrow(from: UnitPoint(x: 0.35, y: 0.72), to: UnitPoint(x: 0.86, y: 0.04), bend: -0.3)
                    .stroke(Color.accentZ, style: StrokeStyle(lineWidth: 3.2, lineCap: .round))
                Text("Znymok · \(area) for an area").font(.hand(14, .bold)).foregroundStyle(.white)
                    .padding(.horizontal, 12).padding(.vertical, 6)
                    .background(RoughRect(seed: 5, amp: 1.2, corner: 12).fill(Color.accentZ))
                    .position(x: 100, y: 122)
            }.frame(width: size.width, height: size.height))
        p.alphaValue = 0
        p.orderFrontRegardless()
        panel = p
        NSAnimationContext.runAnimationGroup { $0.duration = 0.4; p.animator().alphaValue = 1 }
        DispatchQueue.main.asyncAfter(deadline: .now() + 6) {
            NSAnimationContext.runAnimationGroup({ $0.duration = 0.6; p.animator().alphaValue = 0 }) { p.close() }
        }
    }
}

// MARK: - App

@MainActor func makeOnboardingWindow() -> NSWindow {
    let w = NSWindow(contentRect: .zero, styleMask: [.titled, .closable, .fullSizeContentView], backing: .buffered, defer: false)
    w.titlebarAppearsTransparent = true; w.titleVisibility = .hidden; w.isMovableByWindowBackground = true
    return w
}

@MainActor final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
    static var shared: AppDelegate!
    var window: NSWindow?
    var panel: NSPanel!
    var statusItem: NSStatusItem!
    var keyMonitor: Any?

    func applicationDidFinishLaunching(_ n: Notification) {
        Fonts.register()
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        statusItem.button?.image = NSImage(systemSymbolName: "scribble", accessibilityDescription: "Znymok")
        let menu = NSMenu()
        menu.addItem(withTitle: "Take Screenshot (stub)", action: nil, keyEquivalent: "")
        menu.addItem(withTitle: "Restart Onboarding", action: #selector(restartOnboarding), keyEquivalent: "")
        menu.addItem(.separator())
        menu.addItem(withTitle: "Quit Prototype", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        statusItem.menu = menu

        let main = NSMenu(), appItem = NSMenuItem(), protoItem = NSMenuItem(title: "Prototype", action: nil, keyEquivalent: "")
        let appMenu = NSMenu(); appMenu.addItem(withTitle: "Quit", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"); appItem.submenu = appMenu
        let pm = NSMenu(title: "Prototype")
        pm.addItem(withTitle: "Previous Variant", action: #selector(prevVariant), keyEquivalent: "[")
        pm.addItem(withTitle: "Next Variant", action: #selector(nextVariant), keyEquivalent: "]")
        pm.addItem(withTitle: "Reset Onboarding", action: #selector(resetOnboarding), keyEquivalent: "r")
        protoItem.submenu = pm
        main.addItem(appItem); main.addItem(protoItem); NSApp.mainMenu = main

        panel = NSPanel(contentRect: NSRect(x: 0, y: 0, width: 380, height: 560), styleMask: [.titled, .utilityWindow, .closable], backing: .buffered, defer: false)
        panel.title = "PROTOTYPE · not part of the design"
        panel.contentView = NSHostingView(rootView: PrototypePanel())
        panel.isFloatingPanel = true; panel.hidesOnDeactivate = false

        let m = Onboarding.shared
        m.onFinish = { [weak self] in self?.closeOnboarding() }
        m.boot()
        if CommandLine.arguments.contains("--relaunched-by-prototype") { log("Q2 ✅ this instance was started by Quit & Reopen") }
        installKeys()
        openOnboarding()
    }

    func openOnboarding() {
        NSApp.setActivationPolicy(.regular) // Dock icon only while Onboarding is open (Snapzy borrow #2)
        if window == nil {
            let w = makeOnboardingWindow()
            w.contentView = NSHostingView(rootView: OnboardingRoot())
            w.delegate = self; w.isReleasedWhenClosed = false
            window = w
        }
        resizeForVariant()
        window?.makeKeyAndOrderFront(nil)
        NSApp.activate()
        if let wf = window?.frame { panel.setFrameTopLeftPoint(NSPoint(x: wf.maxX + 16, y: wf.maxY)) }
        panel.orderFront(nil)
    }

    func resizeForVariant() {
        guard let w = window else { return }
        let size = variants.first { $0.key == Onboarding.shared.variant }!.size
        let vis = (w.screen ?? NSScreen.main)!.visibleFrame
        let s = CGSize(width: min(size.width, vis.width - 440), height: min(size.height, vis.height - 40)) // clamp, keep room for the panel
        Chrome.apply(to: w, variant: Onboarding.shared.variant)
        w.setContentSize(s); w.center()
        w.setFrameOrigin(NSPoint(x: max(vis.minX + 10, w.frame.minX - 200), y: w.frame.minY))
        panel?.setFrameTopLeftPoint(NSPoint(x: w.frame.maxX + 16, y: w.frame.maxY))
    }

    func cycle(_ d: Int) {
        let m = Onboarding.shared
        let i = variants.firstIndex { $0.key == m.variant } ?? 0
        m.variant = variants[(i + d + variants.count) % variants.count].key
        log("variant → \(m.variant)")
        resizeForVariant()
    }
    @objc func prevVariant() { cycle(-1) }
    @objc func nextVariant() { cycle(1) }
    @objc func resetOnboarding() { Onboarding.shared.reset() }
    @objc func restartOnboarding() { Onboarding.shared.step = .welcome; openOnboarding() }

    func closeOnboarding() { window?.close() }
    func windowWillClose(_ n: Notification) {
        guard (n.object as? NSWindow) === window else { return }
        let m = Onboarding.shared
        if !m.screenGranted { log("window closed early — Screen Recording missing, will resume at \(m.step.title) next time") }
        panel.orderOut(nil)
        NSApp.setActivationPolicy(.accessory)
        log("Onboarding closed — Dock icon gone; status item menu → Restart Onboarding")
    }

    /// Return = Continue, Esc = Back (or Close on Welcome) — Snapzy borrow #4.
    func installKeys() {
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] e in
            let m = Onboarding.shared
            guard e.window === self?.window, m.recording == nil, e.modifierFlags.intersection([.command, .option, .control]).isEmpty else { return e }
            switch Int(e.keyCode) {
            case 36, 76: if m.canContinue { m.next() }; return nil
            case 53: m.step == .welcome ? self?.window?.close() : m.back(); return nil
            default: return e
            }
        }
    }
}

// Snapshot mode (for the agent's own visual check): every variant × step → PNG in the container tmp.
if CommandLine.arguments.contains("--snapshot") {
    MainActor.assumeIsolated {
        _ = NSApplication.shared
        Fonts.register()
        let m = Onboarding.shared
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("snapshots")
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        // --walk: one live window per variant, steps advanced in place (like a user walking them)
        let walk = CommandLine.arguments.contains("--walk")
        var windows: [NSWindow] = []
        for dark in walk ? [false] : [false, true] {
            NSApp.appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
            for v in variants {
                m.variant = v.key
                var live: NSHostingView<AnyView>?
                for s in Step.allCases {
                    m.step = s
                    if s == .screenRecording { m.requestedOnce = true; m.needsRelaunch = true } else { m.requestedOnce = false; m.needsRelaunch = false }
                    if s == .keyTest { m.tested = [.area] } else { m.tested = [] }
                    m.systemOn = ["full": true, "area": false, "toolbar": true]
                    let host: NSHostingView<AnyView>
                    if walk, let live { host = live } else {
                        host = NSHostingView(rootView: AnyView(OnboardingRoot().frame(width: v.size.width, height: v.size.height)))
                        host.frame = CGRect(origin: .zero, size: v.size)
                        host.appearance = NSApp.appearance
                        let win = makeOnboardingWindow()
                        win.setContentSize(v.size); win.contentView = host
                        Chrome.apply(to: win, variant: v.key); host.layoutSubtreeIfNeeded()
                        win.setFrameOrigin(NSPoint(x: -20000, y: 0)); win.orderFront(nil)
                        windows.append(win)
                        live = host
                    }
                    RunLoop.current.run(until: Date().addingTimeInterval(0.6))
                    let frameView = host.superview ?? host   // theme frame: includes the traffic lights
                    guard let rep = frameView.bitmapImageRepForCachingDisplay(in: frameView.bounds) else { continue }
                    frameView.cacheDisplay(in: frameView.bounds, to: rep)
                    let url = dir.appendingPathComponent("\(v.key)-\(s.rawValue)-\(s.title.replacingOccurrences(of: " ", with: ""))\(dark ? "-dark" : "").png")
                    try? rep.representation(using: .png, properties: [:])?.write(to: url)
                }
            }
        }
        print(dir.path)
    }
    exit(0)
}

MainActor.assumeIsolated {
    let app = NSApplication.shared
    let d = AppDelegate(); AppDelegate.shared = d
    app.delegate = d
    withExtendedLifetime(d) { app.run() }
}
