// PROTOTYPE — throwaway (#124), round 4.
// G won round 3 (stepper in the title bar row). Now: the traffic lights sit on the same centre line
// as the stepper, and J/K/L/M try what else lives in that row (brand, close button, compact height,
// one tinted surface) — Snapzy's onboarding header as the reference.
//
// Alignment trick: the window gets an empty NSToolbar (.unified ≈ 52pt or .unifiedCompact), which is
// how macOS itself makes a taller title bar and re-centres the traffic lights. The header row then
// reads the *measured* button centre from Chrome, so it lines up on any macOS version.

import AppKit
import SwiftUI

@MainActor final class Chrome: ObservableObject {
    static let shared = Chrome()
    /// Distance from the window's top edge to the traffic lights' centre line.
    @Published var centerY: CGFloat = 26
    /// Right edge of the zoom button (where header content may start).
    @Published var lightsMaxX: CGFloat = 78

    var headerHeight: CGFloat { centerY * 2 }

    /// Per-variant window chrome: which toolbar style (= title bar height) and whether the lights show.
    static func style(for v: String) -> (toolbar: NSWindow.ToolbarStyle?, hideLights: Bool) {
        switch v {
        case "G", "J", "M", "O", "P": (.unified, false)
        case "N": (.unified, true)
        case "K": (.unifiedCompact, false)
        case "L": (.unified, true)
        default: (nil, false)
        }
    }

    static func apply(to w: NSWindow, variant v: String) {
        let s = style(for: v)
        if let t = s.toolbar {
            if w.toolbar == nil { let tb = NSToolbar(identifier: "proto.chrome"); tb.showsBaselineSeparator = false; w.toolbar = tb }
            w.toolbarStyle = t
        } else { w.toolbar = nil }
        w.titlebarSeparatorStyle = .none
        for b in [NSWindow.ButtonType.closeButton, .miniaturizeButton, .zoomButton] { w.standardWindowButton(b)?.isHidden = s.hideLights }
        w.layoutIfNeeded()
        measure(w)
        DispatchQueue.main.async { measure(w) }
    }

    static func measure(_ w: NSWindow) {
        guard let close = w.standardWindowButton(.closeButton), let zoom = w.standardWindowButton(.zoomButton) else { return }
        let c = close.convert(close.bounds, to: nil), z = zoom.convert(zoom.bounds, to: nil)
        let cy = (w.frame.height - c.midY).rounded()
        if cy > 4, cy != shared.centerY { shared.centerY = cy }
        if z.maxX > 0, z.maxX.rounded() != shared.lightsMaxX { shared.lightsMaxX = z.maxX.rounded() }
    }
}

/// The app's mark + name, as it would sit in the header.
struct Brand: View {
    var size: CGFloat = 26
    var body: some View {
        HStack(spacing: 9) {
            RoundedRectangle(cornerRadius: size * 0.26, style: .continuous).fill(Color.accentZ)
                .frame(width: size, height: size)
                .overlay { Image(systemName: "scribble").font(.system(size: size * 0.55, weight: .bold)).foregroundStyle(.white) }
            Text("Znymok").font(.hand(size * 0.66, .bold))
        }
    }
}

/// StageBody with knobs: eyebrow on/off, column background.
struct StageBody2: View {
    @ObservedObject var m = Onboarding.shared
    var eyebrow = false
    var tint: Color? = nil
    var body: some View {
        HStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 0) {
                if eyebrow {
                    Text("STEP \(m.step.rawValue + 1) OF \(Step.allCases.count)").font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.secondary).kerning(1).padding(.bottom, 6)
                }
                StageText(); Spacer(); StageFooter()
            }
            .frame(width: 380).padding(.vertical, 28).padding(.horizontal, 34)
            VariantC().stage.padding(.horizontal, 22).padding(.bottom, 22).padding(.top, 14)
        }
    }
}

// MARK: - J · Snapzy header: lights · brand · centred stepper, one row

struct VariantJ: View {
    @ObservedObject var m = Onboarding.shared
    @ObservedObject var c = Chrome.shared
    var body: some View {
        VStack(spacing: 0) {
            ZStack {
                HStack { Brand(size: 24); Spacer() }.padding(.leading, c.lightsMaxX + 22)
                ClassicStepper(labels: .trailing, circle: 22).fixedSize()
            }
            .padding(.trailing, 24)
            .frame(height: c.headerHeight).frame(maxWidth: .infinity)
            .overlay(alignment: .bottom) { Divider() }
            StageBody2()
        }
        .background(Color(nsColor: .windowBackgroundColor))
        .animation(.spring(duration: 0.45), value: m.step)
    }
}

// MARK: - K · Compact: short title bar, small circles, only the current step is named

struct VariantK: View {
    @ObservedObject var m = Onboarding.shared
    @ObservedObject var c = Chrome.shared
    var body: some View {
        VStack(spacing: 0) {
            ClassicStepper(labels: .trailing, circle: 18, currentLabelOnly: true, lineWidth: 34).fixedSize()
                .frame(height: c.headerHeight).frame(maxWidth: .infinity)
                .overlay(alignment: .bottom) { Divider() }
            StageBody2(eyebrow: true)
        }
        .background(Color(nsColor: .windowBackgroundColor))
        .animation(.spring(duration: 0.45), value: m.step)
    }
}

// MARK: - L · No traffic lights: brand left, stepper centre, a close button right (exactly Snapzy)

struct VariantL: View {
    @ObservedObject var m = Onboarding.shared
    @ObservedObject var c = Chrome.shared
    var body: some View {
        VStack(spacing: 0) {
            ZStack {
                HStack {
                    Brand(size: 26)
                    Spacer()
                    Button { AppDelegate.shared?.window?.close() } label: {
                        Image(systemName: "xmark").font(.system(size: 11, weight: .bold)).foregroundStyle(.secondary)
                            .frame(width: 26, height: 26).background(Circle().fill(Color.secondary.opacity(0.12)))
                    }.buttonStyle(.plain).help("Close (Znymok asks again next launch)")
                }
                ClassicStepper(labels: .trailing, circle: 22).fixedSize()
            }
            .padding(.horizontal, 24)
            .frame(height: 64).frame(maxWidth: .infinity)
            .overlay(alignment: .bottom) { Divider() }
            StageBody2()
        }
        .background(Color(nsColor: .windowBackgroundColor))
        .animation(.spring(duration: 0.45), value: m.step)
    }
}

// MARK: - M · One surface: header and text column share the paper tint, no divider, stage is the card

struct VariantM: View {
    @ObservedObject var m = Onboarding.shared
    @ObservedObject var c = Chrome.shared
    var body: some View {
        VStack(spacing: 0) {
            ZStack {
                HStack { Brand(size: 24); Spacer() }.padding(.leading, c.lightsMaxX + 22)
                ClassicStepper(labels: .trailing, circle: 22).fixedSize()
            }
            .padding(.trailing, 24)
            .frame(height: c.headerHeight).frame(maxWidth: .infinity)
            StageBody2(eyebrow: true)
        }
        .background(Color.paper)
        .animation(.spring(duration: 0.45), value: m.step)
    }
}
