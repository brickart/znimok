// PROTOTYPE — throwaway (#124). Hand-Drawn bits: rough shapes, Playpen Sans, key caps.

import AppKit
import SwiftUI

// MARK: - Palette

extension Color {
    static let accentZ = Color(red: 0.93, green: 0.30, blue: 0.16) // EditorAccent
    static let paper = Color(nsColor: NSColor(name: nil) { $0.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
        ? NSColor(red: 0.13, green: 0.125, blue: 0.12, alpha: 1) : NSColor(red: 0.985, green: 0.97, blue: 0.94, alpha: 1) })
    static let ink = Color(nsColor: NSColor(name: nil) { $0.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
        ? NSColor(white: 0.93, alpha: 1) : NSColor(red: 0.12, green: 0.12, blue: 0.14, alpha: 1) })
    static let marker = Color(red: 0.98, green: 0.79, blue: 0.10)
    static let okGreen = Color(red: 0.22, green: 0.66, blue: 0.32)
}

// MARK: - Font

enum Fonts {
    static func register() {
        guard let url = Bundle.main.url(forResource: "PlaypenSans[wght]", withExtension: "ttf") else {
            print("⚠️ Playpen Sans not bundled"); return
        }
        CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
    }
}
extension Font {
    static func hand(_ size: CGFloat, _ weight: Font.Weight = .regular) -> Font {
        .custom("Playpen Sans", size: size).weight(weight)
    }
}

// MARK: - Rough shapes (deterministic wobble from a seed — ADR 0013 spirit)

struct Rng { var s: UInt64
    mutating func next() -> CGFloat { s = s &* 6364136223846793005 &+ 1442695040888963407; return CGFloat((s >> 33) % 10_000) / 10_000 }
    mutating func j(_ a: CGFloat) -> CGFloat { (next() - 0.5) * 2 * a }
}

func roughLine(_ p: inout Path, _ a: CGPoint, _ b: CGPoint, _ r: inout Rng, amp: CGFloat) {
    let len = hypot(b.x - a.x, b.y - a.y), k = min(amp, len / 40 + 0.6)
    for _ in 0..<2 {
        let s = CGPoint(x: a.x + r.j(k), y: a.y + r.j(k)), e = CGPoint(x: b.x + r.j(k), y: b.y + r.j(k))
        let m = CGPoint(x: (a.x + b.x) / 2 + r.j(k * 1.6), y: (a.y + b.y) / 2 + r.j(k * 1.6))
        p.move(to: s); p.addQuadCurve(to: e, control: m)
    }
}

struct RoughRect: Shape {
    var seed: UInt64 = 1; var amp: CGFloat = 1.8; var corner: CGFloat = 10
    func path(in rect: CGRect) -> Path {
        var p = Path(), r = Rng(s: seed)
        let c = min(corner, rect.width / 3, rect.height / 3), R = rect.insetBy(dx: 2, dy: 2)
        let pts = [CGPoint(x: R.minX + c, y: R.minY), CGPoint(x: R.maxX - c, y: R.minY),
                   CGPoint(x: R.maxX, y: R.minY + c), CGPoint(x: R.maxX, y: R.maxY - c),
                   CGPoint(x: R.maxX - c, y: R.maxY), CGPoint(x: R.minX + c, y: R.maxY),
                   CGPoint(x: R.minX, y: R.maxY - c), CGPoint(x: R.minX, y: R.minY + c)]
        // closed, slightly wobbly outline first, so `.fill` has an area to fill
        let corners = [CGPoint(x: R.maxX, y: R.minY), CGPoint(x: R.maxX, y: R.maxY), CGPoint(x: R.minX, y: R.maxY), CGPoint(x: R.minX, y: R.minY)]
        p.move(to: pts[0])
        for k in 0..<4 {
            let a = pts[k * 2 + 1], ctl = corners[k], b = pts[(k * 2 + 2) % 8]
            p.addLine(to: CGPoint(x: a.x + r.j(amp * 0.4), y: a.y + r.j(amp * 0.4)))
            p.addQuadCurve(to: b, control: ctl)
        }
        p.closeSubpath()
        for i in stride(from: 0, to: 8, by: 2) { roughLine(&p, pts[i], pts[i + 1], &r, amp: amp) }
        // corners
        let cs = [(pts[1], CGPoint(x: R.maxX, y: R.minY), pts[2]), (pts[3], CGPoint(x: R.maxX, y: R.maxY), pts[4]),
                  (pts[5], CGPoint(x: R.minX, y: R.maxY), pts[6]), (pts[7], CGPoint(x: R.minX, y: R.minY), pts[0])]
        for (a, ctl, b) in cs { p.move(to: a); p.addQuadCurve(to: CGPoint(x: b.x + r.j(0.8), y: b.y + r.j(0.8)), control: ctl) }
        return p
    }
}

struct RoughEllipse: Shape {
    var seed: UInt64 = 3
    func path(in rect: CGRect) -> Path {
        var p = Path(), r = Rng(s: seed)
        for pass in 0..<2 {
            let n = 28, start = r.next() * .pi * 2
            for i in 0...n + 2 {
                let t = start + CGFloat(i) / CGFloat(n) * .pi * 2
                let pt = CGPoint(x: rect.midX + cos(t) * (rect.width / 2 + r.j(1.6)), y: rect.midY + sin(t) * (rect.height / 2 + r.j(1.6)))
                i == 0 ? p.move(to: pt) : p.addLine(to: pt)
            }
            _ = pass
        }
        return p
    }
}

struct RoughArrow: Shape {
    var from: UnitPoint, to: UnitPoint, bend: CGFloat = 0.25, seed: UInt64 = 7
    func path(in rect: CGRect) -> Path {
        var p = Path(), r = Rng(s: seed)
        let a = CGPoint(x: rect.minX + from.x * rect.width, y: rect.minY + from.y * rect.height)
        let b = CGPoint(x: rect.minX + to.x * rect.width, y: rect.minY + to.y * rect.height)
        let mid = CGPoint(x: (a.x + b.x) / 2 - (b.y - a.y) * bend, y: (a.y + b.y) / 2 + (b.x - a.x) * bend)
        for _ in 0..<2 { p.move(to: CGPoint(x: a.x + r.j(1.5), y: a.y + r.j(1.5))); p.addQuadCurve(to: b, control: CGPoint(x: mid.x + r.j(3), y: mid.y + r.j(3))) }
        let ang = atan2(b.y - mid.y, b.x - mid.x), L: CGFloat = 16
        for d in [CGFloat.pi * 0.82, -CGFloat.pi * 0.82] {
            roughLine(&p, b, CGPoint(x: b.x + cos(ang + d) * L, y: b.y + sin(ang + d) * L), &r, amp: 1)
        }
        return p
    }
}

/// Marker-pen underline/highlight behind text.
struct MarkerUnderline: ViewModifier {
    var color: Color = .marker
    func body(content: Content) -> some View {
        content.background(alignment: .bottom) {
            RoughRect(seed: 11, amp: 1, corner: 3).fill(color.opacity(0.55)).frame(height: 12).offset(y: -2).padding(.horizontal, -4)
        }
    }
}
extension View { func marker(_ c: Color = .marker) -> some View { modifier(MarkerUnderline(color: c)) } }

// MARK: - Key caps

/// A key cap. `down` presses it like a piano key (sinks, shadow collapses, fills with accent).
struct KeyCap: View {
    var label: String
    var down = false
    var lit = false
    var size: CGFloat = 34
    var sketch = true
    var dim = false
    var body: some View {
        let w = label.count > 1 ? size * 1.9 : size
        ZStack {
            if sketch {
                RoughRect(seed: UInt64(label.unicodeScalars.first?.value ?? 1), amp: 1.2, corner: 7)
                    .fill(lit ? Color.accentZ.opacity(0.9) : Color.paper)
                RoughRect(seed: UInt64(label.unicodeScalars.first?.value ?? 1) + 5, amp: 1.2, corner: 7)
                    .stroke(Color.ink.opacity(dim ? 0.3 : 0.85), lineWidth: 1.6)
            } else {
                RoundedRectangle(cornerRadius: 7).fill(lit ? Color.accentZ : Color(nsColor: .controlBackgroundColor))
                RoundedRectangle(cornerRadius: 7).strokeBorder(Color.primary.opacity(dim ? 0.12 : 0.25))
            }
            Text(label).font(sketch ? .hand(size * 0.45, .semibold) : .system(size: size * 0.42, weight: .medium))
                .foregroundStyle(lit ? .white : (dim ? Color.ink.opacity(0.3) : Color.ink))
        }
        .frame(width: w, height: size)
        .background(alignment: .bottom) {
            RoundedRectangle(cornerRadius: 7).fill(Color.ink.opacity(dim ? 0.05 : 0.18))
                .frame(width: w, height: size).offset(y: down ? 1 : 4)
        }
        .offset(y: down ? 3 : 0)
        .scaleEffect(down ? 0.96 : 1)
        .animation(.spring(response: 0.18, dampingFraction: 0.55), value: down)
        .animation(.easeOut(duration: 0.2), value: lit)
        .accessibilityLabel(label)
    }
}

/// A row of key caps for a combo, wired to the live held modifiers and hotkey state.
struct ComboCaps: View {
    @ObservedObject var m = Onboarding.shared
    var action: Action
    var size: CGFloat = 34
    var sketch = true
    var body: some View {
        let c = m.active[action]!
        HStack(spacing: size * 0.22) {
            ForEach(Array(c.capLabels.enumerated()), id: \.offset) { i, l in
                let isKey = i == c.capLabels.count - 1
                let modDown = !isKey && heldContains(l)
                let fire = m.firing.contains(action)
                KeyCap(label: l, down: fire || modDown, lit: fire || (m.tested.contains(action) && m.step == .keyTest) || (isKey ? false : modDown && m.step == .keyTest),
                       size: size, sketch: sketch)
            }
        }
    }
    func heldContains(_ l: String) -> Bool {
        switch l { case "⌘": m.heldMods & cmdKeyC != 0; case "⇧": m.heldMods & shiftKeyC != 0
        case "⌥": m.heldMods & optKeyC != 0; case "⌃": m.heldMods & ctlKeyC != 0; default: false }
    }
}
// Carbon constants without importing Carbon here
let cmdKeyC = 1 << 8, shiftKeyC = 1 << 9, optKeyC = 1 << 11, ctlKeyC = 1 << 12

/// Small "esc / return" footer caps (Snapzy borrow #4).
struct FooterHint: View {
    var key: String; var text: String; var sketch = true
    var body: some View {
        HStack(spacing: 6) { KeyCap(label: key, size: 20, sketch: sketch); Text(text).font(.system(size: 11)).foregroundStyle(.secondary) }
    }
}

/// A hand-drawn button.
struct SketchButton: View {
    var title: String; var primary = true; var enabled = true; var action: () -> Void
    @State private var hover = false
    var body: some View {
        Button(action: action) {
            Text(title).font(.hand(16, .semibold)).foregroundStyle(primary ? .white : Color.ink)
                .padding(.horizontal, 22).padding(.vertical, 9)
                .background { RoughRect(seed: UInt64(title.count) + 20, amp: 1.4, corner: 9).fill(primary ? Color.accentZ : Color.paper) }
                .overlay { RoughRect(seed: UInt64(title.count) + 31, amp: 1.4, corner: 9).stroke(Color.ink.opacity(0.85), lineWidth: 1.6) }
                .rotationEffect(.degrees(hover && enabled ? -1 : 0))
                .opacity(enabled ? 1 : 0.4)
        }
        .buttonStyle(.plain).disabled(!enabled).onHover { hover = $0 }
        .animation(.spring(duration: 0.2), value: hover)
    }
}
