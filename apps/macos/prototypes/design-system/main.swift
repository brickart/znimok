// PROTOTYPE — throwaway, for "Prototype · Design system" (#130). Never merged.
// One window, one specimen sheet with every common element, four variants of how far the
// Hand-Drawn Style reaches into the chrome. Floating pill: ⌘[ / ⌘] cycle variants, ⌘D light/dark.
//   ./build.sh run                       open it
//   ./build.sh snap                      write snapshots/<variant>-<light|dark>.png and quit

import AppKit
import SwiftUI

struct Root: View {
    @ObservedObject var d = Demo.shared
    var body: some View {
        ZStack(alignment: .bottom) {
            ScrollView { Sheet() }.background(d.variant.t.bg)
            Switcher().padding(.bottom, 16)
        }
    }
}

/// The PROTOTYPE switcher — deliberately not part of any design.
struct Switcher: View {
    @ObservedObject var d = Demo.shared
    var body: some View {
        HStack(spacing: 12) {
            Text("PROTOTYPE").font(.system(size: 10, weight: .heavy, design: .monospaced)).opacity(0.6)
            Button { d.cycle(-1) } label: { Image(systemName: "chevron.left") }.keyboardShortcut("[", modifiers: .command)
            Text("\(d.variant.rawValue) · \(d.variant.name)").font(.system(size: 13, weight: .bold, design: .monospaced)).frame(minWidth: 300)
            Button { d.cycle(1) } label: { Image(systemName: "chevron.right") }.keyboardShortcut("]", modifiers: .command)
            Divider().frame(height: 16).overlay(Color.white.opacity(0.3))
            Button { d.dark.toggle() } label: { Image(systemName: d.dark ? "moon.fill" : "sun.max.fill") }.keyboardShortcut("d", modifiers: .command)
        }
        .buttonStyle(.plain)
        .foregroundStyle(.white)
        .padding(.horizontal, 18).padding(.vertical, 10)
        .background(Capsule().fill(Color(white: 0.08)).shadow(color: .black.opacity(0.35), radius: 10, y: 4))
        .environment(\.colorScheme, .dark)
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    var window: NSWindow!
    func applicationDidFinishLaunching(_ n: Notification) {
        Fonts.register()
        Demo.shared.applyAppearance()
        let menu = NSMenu(), item = NSMenuItem(), sub = NSMenu()
        sub.addItem(withTitle: "Quit", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        item.submenu = sub; menu.addItem(item); NSApp.mainMenu = menu

        if let i = CommandLine.arguments.firstIndex(of: "--snapshot"), i + 1 < CommandLine.arguments.count {
            snapshot(to: URL(fileURLWithPath: CommandLine.arguments[i + 1])); return
        }
        window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 1240, height: 900),
                          styleMask: [.titled, .closable, .resizable, .miniaturizable], backing: .buffered, defer: false)
        window.title = "Design system — PROTOTYPE (#130)"
        window.contentView = NSHostingView(rootView: Root())
        window.center(); window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }
    func applicationShouldTerminateAfterLastWindowClosed(_ s: NSApplication) -> Bool { true }

    /// Renders every variant in light and dark to PNGs, then quits.
    func snapshot(to dir: URL) {
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let d = Demo.shared, saved = (d.variant, d.dark)
        var jobs: [(V, Bool)] = V.allCases.flatMap { v in [(v, false), (v, true)] }
        let host = NSHostingView(rootView: Sheet())
        let w = NSWindow(contentRect: NSRect(x: -6000, y: 0, width: 1240, height: 1800), styleMask: [.borderless], backing: .buffered, defer: false)
        w.contentView = host; w.orderFrontRegardless()
        func next() {
            guard let (v, dark) = jobs.first else { d.variant = saved.0; d.dark = saved.1; NSApp.terminate(nil); return }
            jobs.removeFirst()
            d.variant = v; d.dark = dark
            w.appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
                let size = host.fittingSize
                w.setContentSize(size); host.frame = NSRect(origin: .zero, size: size)
                host.layoutSubtreeIfNeeded()
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
                    guard let rep = host.bitmapImageRepForCachingDisplay(in: host.bounds) else { next(); return }
                    host.cacheDisplay(in: host.bounds, to: rep)
                    let url = dir.appendingPathComponent("\(v.rawValue)-\(dark ? "dark" : "light").png")
                    try? rep.representation(using: .png, properties: [:])?.write(to: url)
                    print("📸 \(url.path)")
                    next()
                }
            }
        }
        next()
    }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.regular)
app.run()
