// PROTOTYPE — throwaway (#130). The specimen sheet: one screen, every common element.
// The sheet's grid is shared harness; only the components and tokens change per variant.

import AppKit
import SwiftUI

struct Sheet: View {
    @ObservedObject var d = Demo.shared
    var body: some View {
        let v = d.variant, t = v.t
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 4) {
                HStack(alignment: .firstTextBaseline, spacing: 12) {
                    ZTitle(text: "Znymok design system", size: 30)
                    ZBadge(text: "\(v.rawValue) · \(v.name)", tone: .neutral)
                    Spacer()
                    Text(d.dark ? "Dark" : "Light").font(t.caption).foregroundStyle(t.muted)
                }
                Text(v.rule).font(t.body).foregroundStyle(t.muted)
            }
            TokenStrip()
            row {
                Card(title: "Buttons") { ButtonsSpec() }
                Card(title: "Toggles & segmented") { TogglesSpec() }
                Card(title: "Fields") { FieldsSpec() }
            }
            row {
                Card(title: "Rows · Settings") { RowsSpec() }
                Card(title: "Popover · Contextual Modifiers") { PopoverSpec() }
                Card(title: "Badges") { BadgesSpec() }
            }
            Card(title: "Editor header · toolbar items") { EditorSpec() }
            row {
                Card(title: "Empty state") { EmptySpec() }
                Card(title: "Error state") { ErrorSpec() }
                Card(title: "Onboarding step") { OnboardingSpec() }
            }
        }
        .padding(.horizontal, 28).padding(.top, 24).padding(.bottom, 80)
        .frame(width: 1240)
        .background(t.bg)
        .environment(\.v, v)
        .foregroundStyle(t.ink)
    }
    func row<C: View>(@ViewBuilder _ c: () -> C) -> some View {
        HStack(alignment: .top, spacing: 16) { c() }.fixedSize(horizontal: false, vertical: true)
    }
}

// MARK: - Tokens

struct TokenStrip: View {
    @Environment(\.v) var v
    var body: some View {
        let t = v.t
        HStack(alignment: .top, spacing: 16) {
            Card(title: "Color") {
                HStack(spacing: 12) {
                    sw("accent", .accentZ); sw("ink", t.ink); sw("muted", t.muted); sw("surface", t.bg)
                    sw("card", t.card); sw("line", t.line); sw("marker", .marker); sw("ok", .okGreen); sw("danger", .danger)
                }
            }
            Card(title: "Type") {
                VStack(alignment: .leading, spacing: 4) {
                    HStack(alignment: .firstTextBaseline) { Text("Title").font(t.title); Text(t.names.title).font(.caption2).foregroundStyle(.secondary) }
                    HStack(alignment: .firstTextBaseline) { Text("Heading").font(t.heading); Text(t.names.heading).font(.caption2).foregroundStyle(.secondary) }
                    HStack(alignment: .firstTextBaseline) { Text("Body text").font(t.body); Text(t.names.body).font(.caption2).foregroundStyle(.secondary) }
                }
            }
            Card(title: "Spacing · radius") {
                HStack(alignment: .bottom, spacing: 8) {
                    ForEach([4, 8, 12, 16, 24], id: \.self) { s in
                        VStack(spacing: 3) {
                            Rectangle().fill(Color.accentZ.opacity(0.5)).frame(width: CGFloat(s), height: CGFloat(s))
                            Text("\(s)").font(.system(size: 9, design: .monospaced)).foregroundStyle(.secondary)
                        }
                    }
                    Spacer().frame(width: 8)
                    VStack(spacing: 3) {
                        RoundedRectangle(cornerRadius: t.radius).strokeBorder(Color.accentZ, lineWidth: 1.5).frame(width: 40, height: 28)
                        Text("r\(Int(t.radius))").font(.system(size: 9, design: .monospaced)).foregroundStyle(.secondary)
                    }
                }
            }
        }.fixedSize(horizontal: false, vertical: true)
    }
    func sw(_ n: String, _ c: Color) -> some View {
        VStack(spacing: 4) {
            RoundedRectangle(cornerRadius: 6).fill(c).frame(width: 30, height: 30)
                .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(Color.primary.opacity(0.15)))
            Text(n).font(.system(size: 9)).foregroundStyle(.secondary).fixedSize()
        }
    }
}

// MARK: - Specs

struct ButtonsSpec: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                ZButton(title: "Copy", kind: .primary, symbol: "doc.on.doc")
                ZButton(title: "Save As…", kind: .secondary)
            }
            HStack(spacing: 8) {
                ZButton(title: "Delete", kind: .destructive)
                ZButton(title: "Open System Settings", kind: .link)
            }
            HStack(spacing: 8) {
                ZButton(title: "Continue", kind: .primary).disabled(true)
                ZButton(title: "Choose…", kind: .secondary, small: true)
                ZIconButton(symbol: "arrow.uturn.backward")
                ZIconButton(symbol: "xmark")
            }
        }
    }
}

struct TogglesSpec: View {
    @ObservedObject var d = Demo.shared
    @Environment(\.v) var v
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack { Text("Launch at login").font(v.t.label); Spacer(); ZSwitch(isOn: $d.launchAtLogin) }
            HStack { Text("Detect secrets").font(v.t.label); Spacer(); ZSwitch(isOn: $d.detectSecrets) }
            ZCheckbox(label: "Play capture sound", isOn: $d.checkbox)
            ZSegmented(options: ["Pixelate", "Blur", "Fill"], sel: $d.seg)
            ZSegmented(options: ["S", "M", "L"], sel: $d.fmt)
        }
    }
}

struct FieldsSpec: View {
    @ObservedObject var d = Demo.shared
    @Environment(\.v) var v
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            ZField(placeholder: "File name", text: $d.name)
            ZField(placeholder: "Search", text: $d.search, symbol: "magnifyingglass")
            HStack { Text("Area").font(v.t.label); Spacer(); ZShortcut(keys: ["⌘", "⇧", "1"]) }
            HStack { Text("Full Screen").font(v.t.label); Spacer(); ZShortcut(keys: ["⌘", "⇧", "2"], recording: true) }
            Label("⌘⇧3 is used by macOS Screenshot.", systemImage: "exclamationmark.triangle.fill")
                .font(v.t.caption).foregroundStyle(Color.warn)
        }
    }
}

struct RowsSpec: View {
    @ObservedObject var d = Demo.shared
    @Environment(\.v) var v
    var body: some View {
        let t = v.t
        VStack(spacing: 0) {
            rowView("power", "Launch Znymok at login", nil) { ZSwitch(isOn: $d.launchAtLogin) }
            ZDivider()
            rowView("ladybug", "Send crash reports", "Never includes your screenshots.") { ZSwitch(isOn: $d.crashReports) }
            ZDivider()
            rowView("folder", "Save to", "~/Desktop") { ZButton(title: "Choose…", small: true) }
            ZDivider()
            rowView("sparkles", "Updates", "Znymok 1.0 (42)") { ZButton(title: "Check Now", small: true) }
        }
        .background {
            switch v {
            case .C: RoughRect(seed: 300, amp: 1.2, corner: 8).stroke(t.line.opacity(0.6), lineWidth: 1.2)
            case .D: RoundedRectangle(cornerRadius: 10).fill(Color.primary.opacity(0.03)).overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(t.line))
            default: RoundedRectangle(cornerRadius: 8).fill(Color(nsColor: .windowBackgroundColor).opacity(0.5))
                .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(t.line))
            }
        }
    }
    func rowView<C: View>(_ icon: String, _ title: String, _ sub: String?, @ViewBuilder trailing: () -> C) -> some View {
        let t = v.t
        return HStack(spacing: 12) {
            if v == .D {
                Image(systemName: icon).font(.system(size: 11, weight: .semibold)).foregroundStyle(Color.accentZ)
                    .frame(width: 22, height: 22).background(RoundedRectangle(cornerRadius: 6).fill(Color.accentZ.opacity(0.13)))
            }
            VStack(alignment: .leading, spacing: 1) {
                Text(title).font(t.label)
                if let s = sub { Text(s).font(t.caption).foregroundStyle(t.muted) }
            }
            Spacer()
            trailing()
        }.padding(.horizontal, 12).padding(.vertical, 9)
    }
}

let swatches: [Color] = [.accentZ, Color(red: 0.95, green: 0.75, blue: 0.1), .okGreen, Color(red: 0.2, green: 0.45, blue: 0.95),
                         Color(red: 0.6, green: 0.3, blue: 0.85), .black, .white, .gray]

struct PopoverSpec: View {
    @ObservedObject var d = Demo.shared
    @Environment(\.v) var v
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 6) {
                chip("Color") { Circle().fill(Color.accentZ).frame(width: 12, height: 12) }
                    .popover(isPresented: $d.popover, arrowEdge: .bottom) { PopoverContent().environment(\.v, v).padding(12) }
                chip("Width") { Capsule().fill(Color.primary).frame(width: 14, height: 3) }
                chip("Fill") { Image(systemName: "circle.slash").font(.system(size: 10)) }
            }
            Text("Static copy of the open popover. Click Color for the real one.").font(v.t.caption).foregroundStyle(v.t.muted)
            PopoverContent().padding(12).frame(width: 220, alignment: .leading).background { surface }
        }
    }
    @ViewBuilder var surface: some View {
        switch v {
        case .C: ZStack { RoughRect(seed: 400, amp: 1.3, corner: 10).fill(Color.paper); RoughRect(seed: 401, amp: 1.3, corner: 10).stroke(Color.ink.opacity(0.8), lineWidth: 1.4) }
        case .D: RoundedRectangle(cornerRadius: 12).fill(Color.warmCard).shadow(color: .black.opacity(0.18), radius: 12, y: 4)
            .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Color.warmLine))
        default: RoundedRectangle(cornerRadius: 10).fill(.regularMaterial).shadow(color: .black.opacity(0.2), radius: 10, y: 3)
            .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(Color(nsColor: .separatorColor)))
        }
    }
    func chip<W: View>(_ label: String, @ViewBuilder well: () -> W) -> some View {
        let w = well()
        return Button { if label == "Color" { d.popover.toggle() } } label: {
            HStack(spacing: 5) {
                Text(label).font(v == .C ? .hand(12, .semibold) : .system(size: 11, weight: .medium))
                w
            }
            .padding(.horizontal, 9).frame(height: 24)
            .background {
                switch v {
                case .C: RoughRect(seed: UInt64(label.count) + 500, amp: 1, corner: 10).stroke(Color.ink.opacity(0.7), lineWidth: 1.3)
                case .D: Capsule().fill(Color.primary.opacity(0.06)).overlay(Capsule().strokeBorder(Color.warmLine))
                default: Capsule().fill(Color.primary.opacity(0.06)).overlay(Capsule().strokeBorder(Color(nsColor: .separatorColor)))
                }
            }
        }.buttonStyle(.plain)
    }
}

struct PopoverContent: View {
    @Environment(\.v) var v
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Color").font(v == .C ? .hand(13, .semibold) : .system(size: 11, weight: .semibold)).foregroundStyle(.secondary)
            LazyVGrid(columns: Array(repeating: GridItem(.fixed(20), spacing: 6), count: 8), spacing: 6) {
                ForEach(swatches.indices, id: \.self) { i in
                    ZStack {
                        if v == .C { RoughEllipse(seed: UInt64(i) + 600).fill(swatches[i]); RoughEllipse(seed: UInt64(i) + 610).stroke(Color.ink.opacity(0.6), lineWidth: 1) }
                        else { Circle().fill(swatches[i]).overlay(Circle().strokeBorder(Color.primary.opacity(0.2))) }
                    }
                    .frame(width: 18, height: 18)
                    .padding(1)
                    .overlay { if i == 0 { Circle().strokeBorder(Color.accentZ, lineWidth: 2).padding(-2) } }
                }
            }
            ZDivider()
            HStack(spacing: 6) {
                ForEach([2, 4, 7], id: \.self) { w in
                    VStack(spacing: 3) {
                        Capsule().fill(Color.primary).frame(width: 26, height: CGFloat(w))
                        Text(w == 2 ? "Thin" : w == 4 ? "Bold" : "Extra").font(v == .C ? .hand(10) : .system(size: 10)).foregroundStyle(.secondary)
                    }
                    .frame(width: 58, height: 34)
                    .background {
                        if w == 4 {
                            if v == .C { RoughRect(seed: 700, amp: 1, corner: 6).fill(Color.marker.opacity(0.5)) }
                            else { RoundedRectangle(cornerRadius: 6).fill(Color.accentZ.opacity(v == .D ? 0.14 : 0.16)) }
                        }
                    }
                }
            }
        }
    }
}

struct BadgesSpec: View {
    @Environment(\.v) var v
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            ZBadge(text: "3 secrets hidden", symbol: "eye.slash.fill", tone: .accent)
            HStack(spacing: 8) {
                ZBadge(text: "Detected", symbol: "sparkle", tone: .neutral)
                ZBadge(text: "Granted", symbol: "checkmark", tone: .success)
                ZBadge(text: "soon", tone: .soon)
            }
            HStack(spacing: 12) {
                ForEach(1...3, id: \.self) { n in NumberMarker(n: n) }
                Text("Number markers (canvas paint, not chrome)").font(v.t.caption).foregroundStyle(v.t.muted)
            }
        }
    }
}

struct NumberMarker: View {
    var n: Int
    var body: some View {
        ZStack {
            RoughEllipse(seed: UInt64(n) + 800).fill(Color.accentZ)
            Text("\(n)").font(.hand(13, .bold)).foregroundStyle(.white)
        }.frame(width: 24, height: 24)
    }
}

// MARK: - Editor

struct EditorSpec: View {
    @ObservedObject var d = Demo.shared
    @Environment(\.v) var v
    let tools = [["cursorarrow", "crop"], ["arrow.up.right", "line.diagonal", "rectangle", "oval", "scribble"], ["textformat", "number"], ["checkerboard.rectangle"]]
    var body: some View {
        VStack(spacing: 0) {
            header
            canvas
        }
        .clipShape(RoundedRectangle(cornerRadius: 10))
        .overlay {
            if v == .C { RoughRect(seed: 900, amp: 1.3, corner: 10).stroke(Color.ink.opacity(0.7), lineWidth: 1.4) }
            else { RoundedRectangle(cornerRadius: 10).strokeBorder(v.t.line) }
        }
    }
    var header: some View {
        HStack(spacing: 12) {
            HStack(spacing: 8) { ForEach([Color.red, .yellow, .green], id: \.self) { Circle().fill($0.opacity(0.85)).frame(width: 12, height: 12) } }
            sep
            HStack(spacing: 2) {
                ForEach(tools.indices, id: \.self) { g in
                    if g > 0 { sep.padding(.horizontal, 4) }
                    ForEach(tools[g], id: \.self) { s in ZIconButton(symbol: s, selected: s == "arrow.up.right") }
                }
            }
            Spacer(minLength: 8)
            HStack(spacing: 6) {
                ForEach(["Color", "Width"], id: \.self) { l in
                    Text(l).font(v == .C ? .hand(12, .semibold) : .system(size: 11, weight: .medium))
                        .padding(.horizontal, 9).frame(height: 24)
                        .background(Capsule().fill(Color.primary.opacity(0.06)))
                }
            }
            Text("100%").font(v == .C ? .hand(12) : .system(size: 11, weight: .medium).monospacedDigit()).foregroundStyle(.secondary)
            HStack(spacing: 2) { ZIconButton(symbol: "arrow.uturn.backward"); ZIconButton(symbol: "arrow.uturn.forward") }
            sep
            ZButton(title: "Copy", kind: .primary, symbol: "doc.on.doc")
            ZButton(title: "Save", kind: .secondary, symbol: "square.and.arrow.down")
        }
        .padding(.leading, 16).padding(.trailing, 12).frame(height: 52)
        .background {
            switch v {
            case .C: Color.paper
            case .D: Color.warmCard
            default: Rectangle().fill(.bar)
            }
        }
        .overlay(alignment: .bottom) { ZDivider() }
    }
    var sep: some View { Rectangle().fill(v == .C ? Color.ink.opacity(0.3) : v.t.line).frame(width: 1, height: 18) }

    var canvas: some View {
        ZStack(alignment: .topTrailing) {
            (v == .D ? Color.warmBg : Color(nsColor: .underPageBackgroundColor))
            FakeShot().padding(.horizontal, 120).padding(.vertical, 22)
            ZBadge(text: "3 secrets hidden", symbol: "eye.slash.fill", tone: .accent).padding(14)
        }.frame(height: 250)
    }
}

/// A fake screenshot with real-looking annotations (the paint is the same in every variant — ADR 0013).
struct FakeShot: View {
    var body: some View {
        ZStack(alignment: .topLeading) {
            RoundedRectangle(cornerRadius: 6).fill(Color(white: 0.99)).shadow(color: .black.opacity(0.25), radius: 8, y: 3)
            VStack(alignment: .leading, spacing: 9) {
                HStack(spacing: 6) { ForEach(0..<3, id: \.self) { _ in Circle().fill(Color(white: 0.85)).frame(width: 9, height: 9) } }
                Text("$ export STRIPE_KEY=").font(.system(size: 13, design: .monospaced)).foregroundColor(Color(white: 0.25))
                    + Text("sk_live_51Hx…").font(.system(size: 13, design: .monospaced)).foregroundColor(.clear)
                ForEach([300, 420, 250, 380], id: \.self) { w in RoundedRectangle(cornerRadius: 2).fill(Color(white: 0.88)).frame(width: CGFloat(w), height: 8) }
            }.padding(16)
            Pixelated().frame(width: 130, height: 20).offset(x: 180, y: 38)
            RoughRect(seed: 5, amp: 2, corner: 4).stroke(Color.accentZ, lineWidth: 2.6).frame(width: 150, height: 34).offset(x: 172, y: 31)
            RoughArrow(from: UnitPoint(x: 0.05, y: 0.95), to: UnitPoint(x: 0.9, y: 0.1), bend: 0.2)
                .stroke(Color.accentZ, style: StrokeStyle(lineWidth: 2.8, lineCap: .round)).frame(width: 140, height: 70).offset(x: 360, y: 60)
            Text("rotate this!").font(.hand(18, .semibold)).foregroundStyle(Color.accentZ).offset(x: 420, y: 130)
            NumberMarker(n: 1).offset(x: 330, y: 22)
        }
    }
}

struct Pixelated: View {
    var body: some View {
        Canvas { ctx, size in
            var r = Rng(s: 12)
            let cell: CGFloat = 5
            for x in stride(from: 0, to: size.width, by: cell) {
                for y in stride(from: 0, to: size.height, by: cell) {
                    ctx.fill(Path(CGRect(x: x, y: y, width: cell, height: cell)), with: .color(Color(white: 0.45 + r.next() * 0.4)))
                }
            }
        }
    }
}

// MARK: - States

struct EmptySpec: View {
    @Environment(\.v) var v
    var body: some View {
        state(art: "shield", symbol: "checkmark.shield", tint: .okGreen,
              title: "No secrets found",
              text: "Znymok checked for API keys, tokens and passwords. Nothing needs hiding.") {
            ZButton(title: "Hide something by hand", kind: .link)
        }
    }
}

struct ErrorSpec: View {
    @Environment(\.v) var v
    var body: some View {
        state(art: "warn", symbol: "exclamationmark.triangle.fill", tint: .danger,
              title: "Couldn’t save the image",
              text: "Znymok can’t write to Desktop. Choose another folder or copy it instead.") {
            HStack(spacing: 8) { ZButton(title: "Choose Folder…", kind: .primary); ZButton(title: "Copy Instead") }
        }
    }
}

extension View {
    @ViewBuilder
    func state<B: View>(art: String, symbol: String, tint: Color, title: String, text: String, @ViewBuilder buttons: () -> B) -> some View {
        StateView(art: art, symbol: symbol, tint: tint, title: title, text: text, buttons: AnyView(buttons()))
    }
}

struct StateView: View {
    @Environment(\.v) var v
    var art: String, symbol: String, tint: Color, title: String, text: String, buttons: AnyView
    var body: some View {
        let t = v.t
        VStack(spacing: 10) {
            switch v {
            case .A: Image(systemName: symbol).font(.system(size: 34)).foregroundStyle(tint)
            case .B, .C: SketchArt(kind: art)
            case .D:
                Image(systemName: symbol).font(.system(size: 22, weight: .semibold)).foregroundStyle(tint)
                    .frame(width: 52, height: 52).background(Circle().fill(tint.opacity(0.13)))
            }
            switch v {
            case .A: Text(title).font(.system(size: 15, weight: .semibold))
            default: Text(title).font(.hand(19, .bold))
            }
            Text(text).font(t.body).foregroundStyle(t.muted).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
            buttons.padding(.top, 2)
        }.frame(maxWidth: .infinity).padding(.vertical, 6)
    }
}

struct OnboardingSpec: View {
    @Environment(\.v) var v
    var body: some View {
        let t = v.t
        VStack(alignment: .leading, spacing: 10) {
            ZTitle(text: "Let Znymok see your screen", size: 22)
            Text("macOS asks once. Znymok only looks when you press a shortcut.").font(t.body).foregroundStyle(t.muted)
            HStack(spacing: 12) {
                Image(systemName: "rectangle.dashed.badge.record").foregroundStyle(Color.accentZ)
                Text("Screen Recording").font(t.label)
                Spacer()
                ZBadge(text: "Granted", symbol: "checkmark", tone: .success)
            }
            .padding(10)
            .background {
                if v == .C { RoughRect(seed: 1000, amp: 1.1, corner: 8).stroke(t.line.opacity(0.6), lineWidth: 1.2) }
                else { RoundedRectangle(cornerRadius: 8).strokeBorder(t.line) }
            }
            HStack {
                KeyCap(label: "esc", size: 20, sketch: v == .C)
                Text("back").font(t.caption).foregroundStyle(t.muted)
                Spacer()
                ZButton(title: "Continue", kind: .primary)
            }
        }
    }
}
