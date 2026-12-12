// PROTOTYPE — throwaway, for "Prototype · Design system" (#130). Never merged.
// Every common element, implemented once per variant. The variants disagree about ONE thing:
// how far the Hand-Drawn Style reaches past the exported image into the chrome.
//   A  System + hand titles   — native controls; Playpen only in big titles (Onboarding variant L as-is)
//   B  System + hand moments  — native controls; hand-drawn badges, empty/error art, titles with marker
//   C  Sketchbook             — everything rough and Playpen: controls too (the line ADR 0013 rejected)
//   D  Crisp custom kit       — own crisp, branded controls on a warm surface; hand only in titles/art

import AppKit
import SwiftUI

// MARK: - Variant + demo state

enum V: String, CaseIterable, Identifiable {
    case A, B, C, D
    var id: String { rawValue }
    var name: String {
        switch self {
        case .A: "System + hand titles"
        case .B: "System + hand moments"
        case .C: "Sketchbook: everything hand-drawn"
        case .D: "Crisp custom kit"
        }
    }
    var rule: String {
        switch self {
        case .A: "Native AppKit controls everywhere. Playpen Sans only in large titles. Nothing rough outside the canvas."
        case .B: "Native controls. Hand-drawn 'moments' where we speak to the user: titles with a marker, badges, empty and error art."
        case .C: "Rough outlines and Playpen Sans on every control. Tests the line ADR 0013 rejected."
        case .D: "Our own crisp, branded controls on a warm surface. Hand-drawn only in titles and illustrations."
        }
    }
}

final class Demo: ObservableObject {
    static let shared = Demo()
    @Published var variant: V = V(rawValue: UserDefaults.standard.string(forKey: "variant") ?? "") ?? .A {
        didSet { UserDefaults.standard.set(variant.rawValue, forKey: "variant") }
    }
    @Published var dark = UserDefaults.standard.bool(forKey: "dark") {
        didSet { UserDefaults.standard.set(dark, forKey: "dark"); applyAppearance() }
    }
    @Published var launchAtLogin = true
    @Published var crashReports = true
    @Published var detectSecrets = true
    @Published var checkbox = true
    @Published var seg = 1
    @Published var fmt = 0
    @Published var name = ""
    @Published var search = "token"
    @Published var tool = 2
    @Published var popover = false
    func applyAppearance() { NSApp.appearance = NSAppearance(named: dark ? .darkAqua : .aqua) }
    func cycle(_ d: Int) {
        let all = V.allCases, i = all.firstIndex(of: variant)!
        variant = all[(i + d + all.count) % all.count]
    }
}

private struct VKey: EnvironmentKey { static let defaultValue: V = .A }
extension EnvironmentValues { var v: V { get { self[VKey.self] } set { self[VKey.self] = newValue } } }

// MARK: - Tokens

func dyn(_ l: NSColor, _ d: NSColor) -> Color {
    Color(nsColor: NSColor(name: nil) { $0.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua ? d : l })
}
func rgb(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1) -> NSColor { NSColor(red: r, green: g, blue: b, alpha: a) }

extension Color {
    static let danger = Color(nsColor: .systemRed)
    static let warn = Color(nsColor: .systemOrange)
    static let warmBg = dyn(rgb(0.965, 0.958, 0.945), rgb(0.105, 0.1, 0.095))
    static let warmCard = dyn(.white, rgb(0.158, 0.152, 0.146))
    static let warmLine = dyn(rgb(0, 0, 0, 0.09), rgb(1, 1, 1, 0.09))
    static let paperCard = dyn(rgb(0.955, 0.935, 0.895), rgb(0.175, 0.168, 0.158))
}

struct Tok {
    var bg: Color, card: Color, ink: Color, muted: Color, line: Color
    var radius: CGFloat
    var title: Font, heading: Font, body: Font, label: Font, caption: Font
    var names: (title: String, heading: String, body: String)
}

extension V {
    var t: Tok {
        let sysCard = Color(nsColor: .controlBackgroundColor)
        let sysLine = Color(nsColor: .separatorColor)
        switch self {
        case .A, .B:
            return Tok(bg: Color(nsColor: .windowBackgroundColor), card: sysCard, ink: .primary, muted: .secondary, line: sysLine,
                       radius: 8, title: .hand(26, .bold), heading: .system(size: 13, weight: .semibold), body: .system(size: 13),
                       label: .system(size: 13), caption: .system(size: 11),
                       names: ("Playpen Sans 26 Bold", "SF Pro 13 Semibold", "SF Pro 13"))
        case .C:
            return Tok(bg: .paper, card: .paperCard, ink: .ink, muted: .ink.opacity(0.6), line: .ink.opacity(0.7),
                       radius: 10, title: .hand(28, .bold), heading: .hand(16, .semibold), body: .hand(13),
                       label: .hand(14), caption: .hand(11),
                       names: ("Playpen Sans 28 Bold", "Playpen Sans 16 Semibold", "Playpen Sans 13"))
        case .D:
            return Tok(bg: .warmBg, card: .warmCard, ink: .primary, muted: .secondary, line: .warmLine,
                       radius: 12, title: .hand(26, .bold), heading: .system(size: 11, weight: .semibold), body: .system(size: 13),
                       label: .system(size: 13, weight: .medium), caption: .system(size: 11),
                       names: ("Playpen Sans 26 Bold", "SF Pro 11 Semibold CAPS", "SF Pro 13"))
        }
    }
}

// MARK: - Containers

struct Card<Content: View>: View {
    @Environment(\.v) var v
    var title: String
    @ViewBuilder var content: Content
    var body: some View {
        let t = v.t
        VStack(alignment: .leading, spacing: 14) {
            Text(v == .D ? title.uppercased() : title).font(t.heading).foregroundStyle(v == .D ? t.muted : t.ink)
                .tracking(v == .D ? 0.6 : 0)
            content
        }
        .padding(16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background {
            switch v {
            case .C:
                ZStack {
                    RoughRect(seed: UInt64(title.count) &* 7, amp: 1.4, corner: 12).fill(t.card)
                    RoughRect(seed: UInt64(title.count) &* 7 + 1, amp: 1.4, corner: 12).stroke(t.line, lineWidth: 1.4)
                }
            case .D:
                RoundedRectangle(cornerRadius: t.radius).fill(t.card)
                    .shadow(color: .black.opacity(0.06), radius: 6, y: 2)
                    .overlay(RoundedRectangle(cornerRadius: t.radius).strokeBorder(t.line))
            default:
                RoundedRectangle(cornerRadius: t.radius).fill(t.card)
                    .overlay(RoundedRectangle(cornerRadius: t.radius).strokeBorder(t.line))
            }
        }
    }
}

struct RoughHLine: Shape {
    var seed: UInt64 = 9
    func path(in rect: CGRect) -> Path {
        var p = Path(), r = Rng(s: seed)
        roughLine(&p, CGPoint(x: rect.minX, y: rect.midY), CGPoint(x: rect.maxX, y: rect.midY), &r, amp: 1.2)
        return p
    }
}

struct RoughCheck: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path(), r = Rng(s: 77)
        let a = CGPoint(x: rect.minX + rect.width * 0.18, y: rect.midY)
        let b = CGPoint(x: rect.minX + rect.width * 0.42, y: rect.maxY - rect.height * 0.18)
        let c = CGPoint(x: rect.maxX - rect.width * 0.12, y: rect.minY + rect.height * 0.15)
        roughLine(&p, a, b, &r, amp: 0.8); roughLine(&p, b, c, &r, amp: 0.8)
        return p
    }
}

struct ZDivider: View {
    @Environment(\.v) var v
    var body: some View {
        if v == .C { RoughHLine().stroke(Color.ink.opacity(0.35), lineWidth: 1).frame(height: 3) }
        else { Rectangle().fill(v.t.line).frame(height: 1) }
    }
}

// MARK: - Buttons

enum Kind { case primary, secondary, destructive, link }

struct ZButton: View {
    @Environment(\.v) var v
    var title: String
    var kind: Kind = .secondary
    var symbol: String? = nil
    var small = false
    var body: some View {
        switch v {
        case .A, .B: system
        case .C: Button {} label: { lbl }.buttonStyle(SketchStyle(kind: kind, small: small))
        case .D: Button {} label: { lbl }.buttonStyle(CrispStyle(kind: kind, small: small))
        }
    }
    @ViewBuilder var lbl: some View {
        if let s = symbol { Label(title, systemImage: s) } else { Text(title) }
    }
    @ViewBuilder var system: some View {
        Group {
            switch kind {
            case .primary: Button {} label: { lbl }.buttonStyle(.borderedProminent).tint(.accentZ)
            case .secondary: Button {} label: { lbl }.buttonStyle(.bordered)
            case .destructive: Button(role: .destructive) {} label: { lbl }.buttonStyle(.bordered)
            case .link: Button {} label: { lbl }.buttonStyle(.link)
            }
        }.controlSize(small ? .small : .regular)
    }
}

struct CrispStyle: ButtonStyle {
    var kind: Kind; var small = false
    @Environment(\.isEnabled) var enabled
    func makeBody(configuration c: Configuration) -> some View {
        let (bg, fg, stroke): (Color, Color, Color) = switch kind {
        case .primary: (.accentZ, .white, .clear)
        case .secondary: (.warmCard, .primary, .warmLine)
        case .destructive: (Color.danger.opacity(0.1), .danger, .clear)
        case .link: (.clear, .accentZ, .clear)
        }
        return c.label
            .font(.system(size: small ? 12 : 13, weight: .semibold))
            .padding(.horizontal, kind == .link ? 2 : (small ? 10 : 14))
            .frame(height: small ? 24 : 30)
            .foregroundStyle(fg)
            .background(RoundedRectangle(cornerRadius: small ? 6 : 8).fill(bg)
                .shadow(color: .black.opacity(kind == .secondary ? 0.06 : 0), radius: 1, y: 1))
            .overlay(RoundedRectangle(cornerRadius: small ? 6 : 8).strokeBorder(stroke))
            .opacity(enabled ? (c.isPressed ? 0.8 : 1) : 0.4)
            .scaleEffect(c.isPressed ? 0.98 : 1)
    }
}

struct SketchStyle: ButtonStyle {
    var kind: Kind; var small = false
    @Environment(\.isEnabled) var enabled
    func makeBody(configuration c: Configuration) -> some View {
        let fill: Color = switch kind { case .primary: .accentZ; case .destructive: Color.danger.opacity(0.15); default: .paper }
        let fg: Color = switch kind { case .primary: .white; case .destructive: .danger; case .link: .accentZ; default: .ink }
        return c.label
            .font(.hand(small ? 12 : 14, .semibold))
            .foregroundStyle(fg)
            .padding(.horizontal, kind == .link ? 2 : (small ? 10 : 16)).padding(.vertical, small ? 3 : 6)
            .background {
                if kind != .link {
                    ZStack {
                        RoughRect(seed: 20, amp: 1.3, corner: 8).fill(fill)
                        RoughRect(seed: 31, amp: 1.3, corner: 8).stroke(Color.ink.opacity(0.85), lineWidth: 1.5)
                    }
                }
            }
            .overlay(alignment: .bottom) {
                if kind == .link { RoughHLine(seed: 4).stroke(Color.accentZ, lineWidth: 1.4).frame(height: 3).offset(y: 2) }
            }
            .opacity(enabled ? 1 : 0.4)
            .rotationEffect(.degrees(c.isPressed ? -1.2 : 0))
    }
}

struct ZIconButton: View {
    @Environment(\.v) var v
    var symbol: String
    var selected = false
    var body: some View {
        let img = Image(systemName: symbol).font(.system(size: 13, weight: .medium)).frame(width: 28, height: 26)
        switch v {
        case .A, .B:
            Button {} label: {
                img.foregroundStyle(selected ? Color.accentZ : .primary)
                    .background(RoundedRectangle(cornerRadius: 6).fill(selected ? Color.accentZ.opacity(0.16) : .clear))
            }.buttonStyle(.borderless)
        case .C:
            Button {} label: {
                img.foregroundStyle(Color.ink)
                    .background { if selected { RoughRect(seed: 8, amp: 1, corner: 6).fill(Color.marker.opacity(0.7)) } }
                    .overlay { if selected { RoughRect(seed: 9, amp: 1, corner: 6).stroke(Color.ink.opacity(0.8), lineWidth: 1.3) } }
            }.buttonStyle(.plain)
        case .D:
            Button {} label: {
                img.foregroundStyle(selected ? .white : .primary)
                    .background(RoundedRectangle(cornerRadius: 7).fill(selected ? Color.accentZ : .clear))
            }.buttonStyle(.plain)
        }
    }
}

// MARK: - Toggles, checkbox, segmented

struct ZSwitch: View {
    @Environment(\.v) var v
    @Binding var isOn: Bool
    var body: some View {
        switch v {
        case .A, .B:
            Toggle("", isOn: $isOn).labelsHidden().toggleStyle(.switch).controlSize(.small).tint(.accentZ)
        case .C:
            Button { withAnimation(.spring(duration: 0.2)) { isOn.toggle() } } label: {
                ZStack(alignment: isOn ? .trailing : .leading) {
                    RoughRect(seed: 41, amp: 1.1, corner: 11).fill(isOn ? Color.accentZ : Color.paper)
                    RoughRect(seed: 42, amp: 1.1, corner: 11).stroke(Color.ink.opacity(0.8), lineWidth: 1.4)
                    ZStack { Circle().fill(Color.paper); RoughEllipse(seed: 6).stroke(Color.ink.opacity(0.8), lineWidth: 1.3) }
                        .frame(width: 15, height: 15).padding(4)
                }.frame(width: 40, height: 23)
            }.buttonStyle(.plain)
        case .D:
            Button { withAnimation(.spring(duration: 0.2)) { isOn.toggle() } } label: {
                ZStack(alignment: isOn ? .trailing : .leading) {
                    Capsule().fill(isOn ? Color.accentZ : Color.primary.opacity(0.14))
                    Circle().fill(.white).shadow(color: .black.opacity(0.2), radius: 1, y: 0.5).padding(2)
                }.frame(width: 32, height: 19)
            }.buttonStyle(.plain)
        }
    }
}

struct ZCheckbox: View {
    @Environment(\.v) var v
    var label: String
    @Binding var isOn: Bool
    var body: some View {
        switch v {
        case .A, .B:
            Toggle(label, isOn: $isOn).toggleStyle(.checkbox).tint(.accentZ)
        case .C:
            Button { isOn.toggle() } label: {
                HStack(spacing: 8) {
                    ZStack {
                        RoughRect(seed: 51, amp: 1, corner: 3).stroke(Color.ink.opacity(0.85), lineWidth: 1.4)
                        if isOn { RoughCheck().stroke(Color.accentZ, style: StrokeStyle(lineWidth: 2.2, lineCap: .round)).padding(1) }
                    }.frame(width: 17, height: 17)
                    Text(label).font(.hand(14)).foregroundStyle(Color.ink)
                }
            }.buttonStyle(.plain)
        case .D:
            Button { isOn.toggle() } label: {
                HStack(spacing: 8) {
                    RoundedRectangle(cornerRadius: 4).fill(isOn ? Color.accentZ : Color.warmCard)
                        .overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(isOn ? .clear : Color.primary.opacity(0.25)))
                        .overlay { if isOn { Image(systemName: "checkmark").font(.system(size: 9, weight: .heavy)).foregroundStyle(.white) } }
                        .frame(width: 15, height: 15)
                    Text(label).font(.system(size: 13, weight: .medium))
                }
            }.buttonStyle(.plain)
        }
    }
}

struct ZSegmented: View {
    @Environment(\.v) var v
    var options: [String]
    @Binding var sel: Int
    @Namespace private var ns
    var body: some View {
        switch v {
        case .A, .B:
            Picker("", selection: $sel) { ForEach(options.indices, id: \.self) { Text(options[$0]).tag($0) } }
                .pickerStyle(.segmented).labelsHidden().fixedSize()
        case .C:
            HStack(spacing: 6) {
                ForEach(options.indices, id: \.self) { i in
                    Button { sel = i } label: {
                        Text(options[i]).font(.hand(13, sel == i ? .bold : .regular)).foregroundStyle(Color.ink)
                            .padding(.horizontal, 12).padding(.vertical, 4)
                            .background { if sel == i { RoughRect(seed: UInt64(i) + 60, amp: 1, corner: 6).fill(Color.marker.opacity(0.7)) } }
                            .overlay { RoughRect(seed: UInt64(i) + 70, amp: 1, corner: 6).stroke(Color.ink.opacity(sel == i ? 0.85 : 0.35), lineWidth: 1.3) }
                    }.buttonStyle(.plain)
                }
            }
        case .D:
            HStack(spacing: 0) {
                ForEach(options.indices, id: \.self) { i in
                    Button { withAnimation(.spring(duration: 0.25)) { sel = i } } label: {
                        Text(options[i]).font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(sel == i ? .primary : .secondary)
                            .padding(.horizontal, 12).frame(height: 24)
                            .background {
                                if sel == i {
                                    RoundedRectangle(cornerRadius: 6).fill(Color.warmCard)
                                        .shadow(color: .black.opacity(0.12), radius: 1.5, y: 1)
                                        .matchedGeometryEffect(id: "pill", in: ns)
                                }
                            }
                    }.buttonStyle(.plain)
                }
            }
            .padding(2)
            .background(RoundedRectangle(cornerRadius: 8).fill(Color.primary.opacity(0.07)))
        }
    }
}

// MARK: - Fields

struct ZField: View {
    @Environment(\.v) var v
    var placeholder: String
    @Binding var text: String
    var symbol: String? = nil
    @FocusState private var focused: Bool
    var body: some View {
        switch v {
        case .A, .B:
            if let s = symbol {
                HStack(spacing: 5) {
                    Image(systemName: s).foregroundStyle(.secondary)
                    TextField(placeholder, text: $text).textFieldStyle(.plain)
                }
                .padding(.horizontal, 7).frame(height: 24)
                .background(RoundedRectangle(cornerRadius: 6).fill(Color(nsColor: .textBackgroundColor)))
                .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(Color(nsColor: .separatorColor)))
            } else {
                TextField(placeholder, text: $text).textFieldStyle(.roundedBorder)
            }
        case .C:
            HStack(spacing: 6) {
                if let s = symbol { Image(systemName: s).foregroundStyle(Color.ink.opacity(0.6)) }
                TextField(placeholder, text: $text).textFieldStyle(.plain).font(.hand(14)).focused($focused)
            }
            .padding(.horizontal, 10).padding(.vertical, 6)
            .background { RoughRect(seed: 90, amp: 1.1, corner: 6).fill(Color.paper) }
            .overlay { RoughRect(seed: 91, amp: 1.1, corner: 6).stroke(focused ? Color.accentZ : Color.ink.opacity(0.7), lineWidth: focused ? 2 : 1.3) }
        case .D:
            HStack(spacing: 6) {
                if let s = symbol { Image(systemName: s).foregroundStyle(.secondary) }
                TextField(placeholder, text: $text).textFieldStyle(.plain).focused($focused)
            }
            .padding(.horizontal, 10).frame(height: 30)
            .background(RoundedRectangle(cornerRadius: 8).fill(Color.primary.opacity(0.05)))
            .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(focused ? Color.accentZ : Color.warmLine, lineWidth: focused ? 2 : 1))
        }
    }
}

struct ZShortcut: View {
    @Environment(\.v) var v
    var keys: [String]
    var recording = false
    var body: some View {
        switch v {
        case .A, .B:
            Text(recording ? "Type shortcut…" : keys.joined())
                .font(.system(.body, design: .rounded).weight(.medium))
                .foregroundStyle(recording ? Color.accentZ : .primary)
                .frame(minWidth: 96).padding(.vertical, 4).padding(.horizontal, 8)
                .background(RoundedRectangle(cornerRadius: 6).fill(Color(nsColor: .quaternaryLabelColor)))
                .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(recording ? Color.accentZ : .clear))
        case .C, .D:
            if recording {
                Text("Type shortcut…").font(v == .C ? .hand(13) : .system(size: 12, weight: .medium)).foregroundStyle(Color.accentZ)
                    .frame(minWidth: 96, minHeight: 24)
                    .overlay {
                        if v == .C { RoughRect(seed: 3, amp: 1, corner: 6).stroke(Color.accentZ, style: StrokeStyle(lineWidth: 1.4, dash: [4, 3])) }
                        else { RoundedRectangle(cornerRadius: 6).strokeBorder(Color.accentZ, style: StrokeStyle(lineWidth: 1.5, dash: [4, 3])) }
                    }
            } else {
                HStack(spacing: 4) { ForEach(keys, id: \.self) { KeyCap(label: $0, size: 24, sketch: v == .C) } }
                    .padding(.bottom, 4)
            }
        }
    }
}

// MARK: - Badges

enum Tone { case accent, neutral, success, soon }

struct ZBadge: View {
    @Environment(\.v) var v
    var text: String
    var symbol: String? = nil
    var tone: Tone = .accent
    var color: Color {
        switch tone { case .accent: .accentZ; case .neutral: .secondary; case .success: .okGreen; case .soon: .secondary }
    }
    var body: some View {
        let content = HStack(spacing: 4) {
            if let s = symbol { Image(systemName: s).font(.system(size: 10, weight: .bold)) }
            Text(text)
        }
        switch v {
        case .A:
            content.font(.system(size: 11, weight: .semibold)).foregroundStyle(color)
                .padding(.horizontal, 7).padding(.vertical, 3)
                .background(Capsule().fill(color.opacity(tone == .soon ? 0.1 : 0.15)))
        case .B, .C:
            content.font(.hand(v == .C ? 13 : 12, .semibold)).foregroundStyle(tone == .accent ? Color.ink : color)
                .padding(.horizontal, 9).padding(.vertical, 3)
                .background {
                    RoughRect(seed: UInt64(text.count) + 13, amp: 1.1, corner: 9)
                        .fill(tone == .accent ? Color.marker.opacity(0.75) : color.opacity(0.12))
                }
                .overlay {
                    RoughRect(seed: UInt64(text.count) + 14, amp: 1.1, corner: 9)
                        .stroke(tone == .accent ? Color.ink.opacity(0.8) : color.opacity(0.7), style: StrokeStyle(lineWidth: 1.3, dash: tone == .soon ? [3, 3] : []))
                }
        case .D:
            content.font(.system(size: 11, weight: .semibold, design: .rounded)).foregroundStyle(tone == .accent ? .white : color)
                .padding(.horizontal, 8).frame(height: 20)
                .background(Capsule().fill(tone == .accent ? Color.accentZ : color.opacity(0.13)))
                .overlay { if tone == .soon { Capsule().strokeBorder(color.opacity(0.4), style: StrokeStyle(lineWidth: 1, dash: [3, 2])) } }
        }
    }
}

// MARK: - Titles

struct ZTitle: View {
    @Environment(\.v) var v
    var text: String
    var size: CGFloat = 24
    var body: some View {
        let base = Text(text).font(.hand(size, .bold)).foregroundStyle(v == .C ? Color.ink : .primary)
        if v == .B || v == .C { base.marker() } else { base }
    }
}

/// Small hand-drawn illustration used by B/C empty + error states.
struct SketchArt: View {
    var kind: String // "shield" or "warn"
    var body: some View {
        ZStack {
            RoughRect(seed: 101, amp: 1.4, corner: 8).fill(Color.paper)
            RoughRect(seed: 102, amp: 1.4, corner: 8).stroke(Color.ink.opacity(0.8), lineWidth: 1.6)
            VStack(alignment: .leading, spacing: 5) {
                ForEach(0..<3, id: \.self) { i in
                    RoughHLine(seed: UInt64(i) + 200).stroke(Color.ink.opacity(0.3), lineWidth: 1.4).frame(width: [44, 30, 38][i], height: 3)
                }
            }.offset(x: -8, y: -4)
            if kind == "shield" {
                RoughEllipse(seed: 31).stroke(Color.okGreen, lineWidth: 2.2).frame(width: 30, height: 30).offset(x: 20, y: 12)
                RoughCheck().stroke(Color.okGreen, style: StrokeStyle(lineWidth: 2.4, lineCap: .round)).frame(width: 16, height: 14).offset(x: 20, y: 12)
            } else {
                Text("!").font(.hand(26, .bold)).foregroundStyle(Color.danger).offset(x: 22, y: 8)
                RoughEllipse(seed: 33).stroke(Color.danger, lineWidth: 2.2).frame(width: 32, height: 32).offset(x: 22, y: 10)
            }
        }.frame(width: 86, height: 62)
    }
}
