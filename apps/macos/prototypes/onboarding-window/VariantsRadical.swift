// PROTOTYPE — throwaway (#124), round 5.
// L won round 4 but reads too close to Snapzy (text column left, fake screen right, stepper on top).
// N/O/P keep what L got right — the whole map visible, brand, an obvious close — and drop the split
// layout entirely:
//   N · Desktop:  the window *is* a sketched Mac; its menu bar is the stepper, the step hangs from it as a menu.
//   O · Canvas:   the window is Znymok's own editor; steps are tools, content is drawn as annotations.
//   P · Deck:     five index cards side by side; the current one is open, the others stay as spines.

import SwiftUI

private struct XKey: PreferenceKey {
    static var defaultValue: [Int: CGFloat] = [:]
    static func reduce(value: inout [Int: CGFloat], nextValue: () -> [Int: CGFloat]) { value.merge(nextValue()) { $1 } }
}

struct CloseX: View {
    var body: some View {
        Button { AppDelegate.shared?.window?.close() } label: {
            Image(systemName: "xmark").font(.system(size: 11, weight: .bold)).foregroundStyle(.secondary)
                .frame(width: 26, height: 26).background(Circle().fill(Color.secondary.opacity(0.12)))
        }.buttonStyle(.plain).help("Close (Znymok asks again next launch)")
    }
}

// MARK: - N · Desktop: menu bar = stepper, the step is the open menu

struct VariantN: View {
    @ObservedObject var m = Onboarding.shared
    @State private var xs: [Int: CGFloat] = [:]
    let panelW: CGFloat = 410

    var body: some View {
        let c = VariantC()
        GeometryReader { geo in
            let W = geo.size.width
            let px = min(max((xs[m.step.rawValue] ?? 200) - 14, 16), W - panelW - 16)
            let stageOnRight = px + panelW / 2 < W / 2
            VStack(spacing: 0) {
                menuBar
                ZStack(alignment: .topLeading) {
                    // the desktop
                    Color.paper
                    DotGrid().opacity(0.5)
                    // what the step shows, on the free side of the desktop
                    let avail = stageOnRight ? W - (px + panelW) - 30 : px - 30
                    if m.step == .ready {
                        // N's own menu bar holds the icon, so the arrow points at it, not at a mock
                        let x0 = px + panelW + 10, x1 = W - 130
                        RoughArrow(from: UnitPoint(x: 0, y: 1), to: UnitPoint(x: 1, y: 0), bend: 0.3)
                            .stroke(Color.accentZ, style: StrokeStyle(lineWidth: 3.2, lineCap: .round))
                            .frame(width: max(x1 - x0, 40), height: 180).offset(x: x0, y: 8)
                        Text("it lives up here").font(.hand(24, .bold)).foregroundStyle(Color.accentZ).rotationEffect(.degrees(-5))
                            .offset(x: W - 250, y: 250)
                            .onAppear { MenuBarPointer.show() }
                    } else {
                    c.stageContent.id(m.step)
                        .transition(m.reduceMotion ? .opacity : .scale(scale: 0.94).combined(with: .opacity))
                        .frame(width: 640).scaleEffect(min(1, max(avail, 1) / 640))
                        .frame(width: max(avail, 1))
                        .frame(maxHeight: .infinity)
                        .offset(x: stageOnRight ? px + panelW + 15 : 15)
                    }
                    // the open "menu"
                    VStack(alignment: .leading, spacing: 0) {
                        StageText(titleSize: 26)
                        StageFooter().padding(.top, 28)
                    }
                    .padding(22).frame(width: panelW)
                    .background {
                        RoundedRectangle(cornerRadius: 12).fill(Color(nsColor: .windowBackgroundColor))
                            .shadow(color: .black.opacity(0.18), radius: 18, y: 8)
                        RoughRect(seed: 500, amp: 1.4, corner: 12).stroke(Color.ink.opacity(0.75), lineWidth: 1.6)
                    }
                    .offset(x: px, y: 6)
                }
            }
        }
        .coordinateSpace(name: "N")
        .onPreferenceChange(XKey.self) { xs = $0 }
        .animation(.spring(duration: 0.5), value: m.step)
    }

    var menuBar: some View {
        HStack(spacing: 2) {
            Brand(size: 22).padding(.trailing, 18)
            ForEach(Step.allCases, id: \.self) { s in title(s) }
            Spacer()
            Image(systemName: "scribble").font(.system(size: 14, weight: .bold)).foregroundStyle(m.step == .ready ? Color.accentZ : Color.ink)
                .padding(.trailing, 10)
            Image(systemName: "wifi").font(.system(size: 12)); Text("9:41").font(.hand(13)).padding(.trailing, 12)
            CloseX()
        }
        .padding(.horizontal, 16).frame(height: 44)
        .background(Color(nsColor: .windowBackgroundColor))
        .overlay(alignment: .bottom) { RoughRect(seed: 501, amp: 0.8, corner: 0).stroke(Color.ink.opacity(0.4), lineWidth: 1).frame(height: 2) }
    }

    func title(_ s: Step) -> some View {
        let cur = s == m.step, done = s.rawValue < m.step.rawValue
        return HStack(spacing: 5) {
            if done { Image(systemName: "checkmark").font(.system(size: 10, weight: .heavy)) }
            else { Text("\(s.rawValue + 1)").font(.system(size: 11, weight: .semibold, design: .rounded)).opacity(0.7) }
            Text(s.title).font(.hand(15, cur ? .bold : .regular))
        }
        .foregroundStyle(cur ? .white : (done ? Color.ink : Color.ink.opacity(0.45)))
        .padding(.horizontal, 10).padding(.vertical, 4)
        .background { if cur { RoughRect(seed: 502, amp: 1, corner: 7).fill(Color.accentZ) } }
        .background(GeometryReader { g in Color.clear.preference(key: XKey.self, value: [s.rawValue: g.frame(in: .named("N")).minX]) })
        .contentShape(Rectangle())
        .onTapGesture { if done { m.step = s } }
        .help(done ? "Go back to \(s.title)" : s.title)
    }
}

struct DotGrid: View {
    var body: some View {
        Canvas { ctx, size in
            var p = Path()
            for x in stride(from: 11.0, to: size.width, by: 22) {
                for y in stride(from: 11.0, to: size.height, by: 22) { p.addEllipse(in: CGRect(x: x, y: y, width: 1.6, height: 1.6)) }
            }
            ctx.fill(p, with: .color(Color.ink.opacity(0.18)))
        }
    }
}

// MARK: - O · Canvas: steps are tools in Znymok's own editor; content drawn as annotations

struct VariantO: View {
    @ObservedObject var m = Onboarding.shared
    @ObservedObject var ch = Chrome.shared

    static let icons: [Step: String] = [.welcome: "hand.wave", .screenRecording: "eye", .shortcutChoice: "command",
                                        .keyTest: "keyboard", .ready: "checkmark.seal"]

    var body: some View {
        let c = VariantC()
        VStack(spacing: 0) {
            // row 1: the tool palette, on the traffic lights' centre line
            HStack(spacing: 6) {
                ForEach(Step.allCases, id: \.self) { s in tool(s) }
            }
            .frame(height: ch.headerHeight).frame(maxWidth: .infinity)
            .overlay(alignment: .trailing) { Text("\(m.step.rawValue + 1) of 5").font(.system(size: 11, weight: .medium)).foregroundStyle(.secondary).padding(.trailing, 20) }
            Divider()
            // row 2: the "inspector": what this tool does + the actions
            HStack(spacing: 12) {
                Text(c.subtitle).font(.system(size: 12)).foregroundStyle(.secondary).lineLimit(1)
                Spacer()
                FooterHint(key: "esc", text: m.step == .welcome ? "close" : "back", sketch: false)
                if m.step == .keyTest && !m.canContinue { Button("Skip") { m.step = .ready }.buttonStyle(.link) }
                Button(m.step == .ready ? "Done" : "Continue") { m.next() }
                    .buttonStyle(.borderedProminent).tint(Color.accentZ).disabled(!m.canContinue)
            }
            .padding(.horizontal, 20).frame(height: 44)
            Divider()
            // the canvas
            ZStack(alignment: .topLeading) {
                Color.paper; DotGrid()
                HStack(alignment: .top, spacing: 0) {
                    VStack(alignment: .leading, spacing: 22) {
                        Text(c.title).font(.hand(40, .bold)).marker().fixedSize(horizontal: false, vertical: true)
                        VStack(alignment: .leading, spacing: 4) { c.tasks }
                            .padding(20).frame(width: 380, alignment: .leading)
                            .background {
                                RoughRect(seed: 600, amp: 1.8, corner: 6).fill(Color(red: 1, green: 0.96, blue: 0.78))
                                    .shadow(color: .black.opacity(0.10), radius: 6, y: 3)
                            }
                            .rotationEffect(.degrees(-1.2))
                    }
                    .frame(width: 430, alignment: .leading).padding(.leading, 40).padding(.top, 36)
                    .id("o\(m.step.rawValue)").transition(.opacity)
                    RoughArrow(from: UnitPoint(x: 0.05, y: 0.2), to: UnitPoint(x: 0.95, y: 0.6), bend: -0.3)
                        .stroke(Color.accentZ, style: StrokeStyle(lineWidth: 2.6, lineCap: .round))
                        .frame(width: 80, height: 80).padding(.top, 220)
                    c.stageContent.id(m.step).transition(m.reduceMotion ? .opacity : .scale(scale: 0.94).combined(with: .opacity))
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
        }
        .background(Color(nsColor: .windowBackgroundColor))
        .animation(.spring(duration: 0.45), value: m.step)
    }

    func tool(_ s: Step) -> some View {
        let cur = s == m.step, done = s.rawValue < m.step.rawValue
        return HStack(spacing: 6) {
            Image(systemName: Self.icons[s]!).font(.system(size: 14, weight: .medium))
            if cur { Text(s.title).font(.system(size: 12, weight: .semibold)) }
        }
        .foregroundStyle(cur ? Color.accentZ : (done ? Color.primary : Color.secondary.opacity(0.6)))
        .padding(.horizontal, cur ? 12 : 9).frame(height: 30)
        .background { RoundedRectangle(cornerRadius: 8).fill(cur ? Color.accentZ.opacity(0.14) : .clear) }
        .overlay(alignment: .topTrailing) {
            if done { Image(systemName: "checkmark.circle.fill").font(.system(size: 10)).foregroundStyle(Color.okGreen).background(Circle().fill(.background)).offset(x: 3, y: -3) }
        }
        .contentShape(Rectangle()).onTapGesture { if done { m.step = s } }
        .help("\(s.rawValue + 1). \(s.title)")
    }
}

// MARK: - P · Deck: the current card open, the other steps as spines either side

struct VariantP: View {
    @ObservedObject var m = Onboarding.shared
    @ObservedObject var ch = Chrome.shared

    var body: some View {
        VStack(spacing: 0) {
            HStack { Spacer(); Brand(size: 22); Spacer() }
                .frame(height: ch.headerHeight)
            HStack(spacing: 12) {
                ForEach(Step.allCases, id: \.self) { s in
                    if s == m.step { openCard.transition(.opacity) } else { spine(s) }
                }
            }
            .padding(.horizontal, 28).padding(.bottom, 28).padding(.top, 4)
        }
        .background(Color.paper)
        .animation(.spring(duration: 0.5), value: m.step)
    }

    var openCard: some View {
        let c = VariantC()
        return VStack(alignment: .leading, spacing: 0) {
            ZStack {
                Color.paper.opacity(0.6)
                c.stageContent.scaleEffect(0.62).id(m.step)
            }
            .frame(height: 230).clipped()
            .overlay(alignment: .bottom) { Divider() }
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 8) {
                    Text("\(m.step.rawValue + 1)").font(.system(size: 11, weight: .bold, design: .rounded)).foregroundStyle(.white)
                        .frame(width: 20, height: 20).background(Circle().fill(Color.accentZ))
                    Text(m.step.title.uppercased()).font(.system(size: 11, weight: .semibold)).kerning(1).foregroundStyle(.secondary)
                }
                StageText(titleSize: 26).padding(.top, 10)
                Spacer(minLength: 10)
                StageFooter()
            }.padding(24)
        }
        .frame(width: 560)
        .background(RoundedRectangle(cornerRadius: 16).fill(Color(nsColor: .windowBackgroundColor)).shadow(color: .black.opacity(0.14), radius: 16, y: 6))
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    func spine(_ s: Step) -> some View {
        let done = s.rawValue < m.step.rawValue
        return VStack(alignment: .leading, spacing: 10) {
            ZStack {
                Circle().fill(done ? Color.accentZ : .clear)
                Circle().strokeBorder(done ? Color.accentZ : Color.secondary.opacity(0.45), lineWidth: 1.5)
                if done { Image(systemName: "checkmark").font(.system(size: 11, weight: .bold)).foregroundStyle(.white) }
                else { Text("\(s.rawValue + 1)").font(.system(size: 12, weight: .semibold, design: .rounded)).foregroundStyle(.secondary) }
            }.frame(width: 26, height: 26)
            Text(s.title).font(.hand(17, .bold)).foregroundStyle(done ? Color.ink : Color.ink.opacity(0.45)).fixedSize(horizontal: false, vertical: true)
            if done { Text(VariantF().summary(s)).font(.system(size: 11)).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true) }
            Spacer()
        }
        .padding(14).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background {
            RoughRect(seed: UInt64(700 + s.rawValue), amp: 1.4, corner: 12).fill(Color(nsColor: .windowBackgroundColor).opacity(done ? 0.9 : 0.5))
            RoughRect(seed: UInt64(710 + s.rawValue), amp: 1.4, corner: 12).stroke(Color.ink.opacity(done ? 0.5 : 0.2), style: StrokeStyle(lineWidth: 1.3, dash: done ? [] : [5, 4]))
        }
        .contentShape(Rectangle()).onTapGesture { if done { m.step = s } }
        .help(done ? "Go back to \(s.title)" : "Step \(s.rawValue + 1)")
    }
}
