// PROTOTYPE — throwaway (#124).
// Variant C · "Stage": a narrow left column of checklist rows with key caps (Snapzy's instruction
// panel, borrowed) and a big right stage — a sketched Mac screen with its own menu bar. Every step
// *shows* something on the stage. The biggest window of the three. ⇧⌘5 sits greyed out on the
// stage keyboard.

import SwiftUI

struct VariantC: View {
    @ObservedObject var m = Onboarding.shared
    var body: some View {
        HStack(spacing: 0) {
            column.frame(width: 380).padding(.vertical, 36).padding(.horizontal, 34)
            stage.padding(22)
        }
        .background(Color(nsColor: .windowBackgroundColor))
        .animation(.spring(duration: 0.5), value: m.step)
    }

    // MARK: Left column

    var column: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("STEP \(m.step.rawValue + 1) OF \(Step.allCases.count)").font(.system(size: 11, weight: .semibold)).foregroundStyle(.secondary).kerning(1)
            Text(title).font(.hand(30, .bold)).padding(.top, 6).fixedSize(horizontal: false, vertical: true).id("t\(m.step.rawValue)")
            Text(subtitle).font(.system(size: 13)).foregroundStyle(.secondary).padding(.top, 8).fixedSize(horizontal: false, vertical: true)
            VStack(alignment: .leading, spacing: 4) { tasks }.padding(.top, 22)
            Spacer()
            HStack {
                FooterHint(key: "esc", text: m.step == .welcome ? "close" : "back", sketch: false)
                Spacer()
                if m.step == .keyTest && !m.canContinue { Button("Skip") { m.step = .ready }.buttonStyle(.link) }
                Button(m.step == .ready ? "Done" : "Continue") { m.next() }
                    .buttonStyle(.borderedProminent).tint(Color.accentZ).controlSize(.large).disabled(!m.canContinue)
                    .keyboardShortcut(.defaultAction)
            }
        }
    }

    var title: String {
        switch m.step {
        case .welcome: Copy.promise
        case .screenRecording: Copy.srTitle
        case .shortcutChoice: "Pick your keys"
        case .keyTest: "Try them"
        case .ready: "You're set"
        }
    }
    var subtitle: String {
        switch m.step {
        case .welcome: Copy.subPromise
        case .screenRecording: Copy.srBody
        case .shortcutChoice: "The macOS shortcuts can stay, or Znymok can take them over."
        case .keyTest: "Press each one. The keys on the right light up; nothing is captured."
        case .ready: "Znymok lives in the menu bar."
        }
    }

    @ViewBuilder var tasks: some View {
        switch m.step {
        case .welcome:
            ForEach(Array(Copy.welcomeBeats.enumerated()), id: \.offset) { _, b in row(icon: b.0, b.1, b.2) }
        case .screenRecording:
            ForEach(Copy.srAssurances, id: \.1) { a in row(icon: a.0, a.1, nil) }
            SRStatusLine(sketch: false).padding(.top, 14)
            if m.srPhase == .needsRelaunch {
                Button("Quit & Reopen") { m.quitAndReopen() }.controlSize(.large).padding(.top, 8)
            }
        case .shortcutChoice:
            ForEach(choiceInfos, id: \.choice) { c in
                Button { m.choice = c.choice } label: {
                    HStack(alignment: .top, spacing: 10) {
                        Image(systemName: m.choice == c.choice ? "largecircle.fill.circle" : "circle").foregroundStyle(m.choice == c.choice ? Color.accentZ : .secondary)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(c.title).font(.system(size: 13, weight: m.choice == c.choice ? .semibold : .regular))
                            Text(c.detail).font(.system(size: 11)).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                        }
                    }.padding(.vertical, 6).contentShape(Rectangle())
                }.buttonStyle(.plain)
            }
            if m.choice == .custom { CustomRecorderRows(sketch: false).padding(.top, 8) }
        case .keyTest:
            ForEach(Action.allCases, id: \.self) { a in
                HStack {
                    Image(systemName: m.tested.contains(a) ? "checkmark.circle.fill" : "circle").foregroundStyle(m.tested.contains(a) ? Color.okGreen : .secondary)
                    Text(a.name).font(.system(size: 13, weight: m.tested.contains(a) ? .regular : .semibold))
                    Spacer()
                    HStack(spacing: 3) { ForEach(m.active[a]!.capLabels, id: \.self) { KeyCap(label: $0, size: 20, sketch: false) } }
                }.padding(.vertical, 6)
            }
        case .ready:
            ReadyList(sketch: false)
        }
    }

    func row(icon: String, _ t: String, _ d: String?) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: icon).frame(width: 20).foregroundStyle(Color.accentZ)
            VStack(alignment: .leading, spacing: 1) {
                Text(t).font(.system(size: 13, weight: .semibold))
                if let d { Text(d).font(.system(size: 11)).foregroundStyle(.secondary) }
            }
        }.padding(.vertical, 5)
    }

    // MARK: Stage

    /// A View of its own that observes the model, so the stage redraws wherever it is embedded.
    var stage: some View { StageView() }

    var stageImpl: some View {
        ZStack(alignment: .top) {
            RoundedRectangle(cornerRadius: 18).fill(Color.paper)
            RoughRect(seed: 200, amp: 2.4, corner: 18).stroke(Color.ink.opacity(0.8), lineWidth: 2)
            VStack(spacing: 0) {
                menuBar
                ZStack { stageContent.id(m.step).transition(m.reduceMotion ? .opacity : .scale(scale: 0.94).combined(with: .opacity)) }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
    }

    var menuBar: some View {
        HStack(spacing: 14) {
            Image(systemName: "apple.logo").font(.system(size: 13))
            Text("Finder").font(.hand(13, .bold))
            Text("File  Edit  View").font(.hand(12)).foregroundStyle(.secondary)
            Spacer()
            ZStack {
                if m.step == .ready { RoughEllipse(seed: 77).stroke(Color.accentZ, lineWidth: 2.4).frame(width: 34, height: 26) }
                Image(systemName: "scribble").font(.system(size: 14, weight: .bold)).foregroundStyle(m.step == .ready ? Color.accentZ : Color.ink)
            }
            Image(systemName: "wifi").font(.system(size: 12)); Text("9:41").font(.hand(12))
        }
        .padding(.horizontal, 20).frame(height: 32)
        .overlay(alignment: .bottom) { RoughRect(seed: 201, amp: 1, corner: 0).stroke(Color.ink.opacity(0.35), lineWidth: 1).frame(height: 2) }
    }

    @ViewBuilder var stageContent: some View {
        switch m.step {
        case .welcome:
            ZStack {
                RoughRect(seed: 210, amp: 2, corner: 10).fill(Color.white.opacity(0.6)).frame(width: 380, height: 230)
                RoughRect(seed: 211, amp: 2, corner: 10).stroke(Color.ink.opacity(0.6), lineWidth: 1.5).frame(width: 380, height: 230)
                VStack(alignment: .leading, spacing: 10) {
                    Text("Error: payment failed").font(.system(size: 14, weight: .semibold, design: .monospaced))
                    Text("token: sk_live_••••••••••••").font(.system(size: 12, design: .monospaced)).blur(radius: 3)
                    Text("retry in 30s").font(.system(size: 12, design: .monospaced)).foregroundStyle(.secondary)
                }.frame(width: 320, alignment: .leading)
                RoughEllipse(seed: 212).stroke(Color.accentZ, lineWidth: 3).frame(width: 250, height: 50).offset(x: -40, y: -26)
                Text("the bug ↑").font(.hand(22, .bold)).foregroundStyle(Color.accentZ).rotationEffect(.degrees(-4)).offset(x: 150, y: 70)
            }
        case .screenRecording:
            VStack(alignment: .leading, spacing: 12) {
                Text("System Settings › Privacy & Security › Screen Recording").font(.hand(13)).foregroundStyle(.secondary)
                HStack {
                    Image(systemName: "scribble").foregroundStyle(Color.accentZ); Text("Znymok").font(.hand(17, .bold)); Spacer()
                    ZStack(alignment: m.screenGranted || m.needsRelaunch ? .trailing : .leading) {
                        Capsule().fill(m.screenGranted || m.needsRelaunch ? Color.okGreen : Color.secondary.opacity(0.3)).frame(width: 44, height: 24)
                        Circle().fill(.white).frame(width: 20).padding(2)
                    }
                }.padding(14).frame(width: 380).background { RoughRect(seed: 220, amp: 1.8, corner: 10).stroke(Color.ink.opacity(0.7), lineWidth: 1.6) }
                if !(m.screenGranted || m.needsRelaunch) {
                    Text("flip this one on ↑").font(.hand(18, .bold)).foregroundStyle(Color.accentZ).padding(.leading, 230)
                }
            }.animation(.spring, value: m.needsRelaunch || m.screenGranted)
        case .shortcutChoice:
            VStack(spacing: 22) {
                HStack(spacing: 40) {
                    ForEach(Action.allCases, id: \.self) { a in
                        VStack(spacing: 10) { ComboCaps(action: a, size: 46, sketch: true); Text(a == .area ? "area" : "full screen").font(.hand(15)).foregroundStyle(.secondary) }
                    }
                    if m.choice == .replace {
                        VStack(spacing: 10) {
                            HStack(spacing: 10) { ForEach(["⇧", "⌘", "5"], id: \.self) { KeyCap(label: $0, size: 46, sketch: true, dim: true) } }
                            Text("toolbar · soon").font(.hand(15)).foregroundStyle(.tertiary)
                        }
                    }
                }
                if m.choice == .replace {
                    SystemRows(sketch: true, showToolbar: false).frame(width: 520).padding(16)
                        .background { RoughRect(seed: 230, amp: 1.6, corner: 12).fill(Color.white.opacity(0.5)) }
                }
            }
        case .keyTest:
            VStack(spacing: 46) {
                ForEach(Action.allCases, id: \.self) { a in
                    VStack(spacing: 12) {
                        ComboCaps(action: a, size: 76, sketch: true)
                        Text(m.tested.contains(a) ? "heard it ✓" : (m.blockedBySystem(a) ? "macOS still answers this one" : a.name.lowercased()))
                            .font(.hand(17, .semibold)).foregroundStyle(m.tested.contains(a) ? Color.okGreen : (m.blockedBySystem(a) ? Color.accentZ : .secondary))
                    }
                }
            }
        case .ready:
            ZStack(alignment: .topTrailing) {
                RoughArrow(from: UnitPoint(x: 0.35, y: 0.75), to: UnitPoint(x: 0.86, y: 0.04), bend: 0.25).stroke(Color.accentZ, style: StrokeStyle(lineWidth: 3.4, lineCap: .round))
                Text("it lives here").font(.hand(26, .bold)).foregroundStyle(Color.accentZ).rotationEffect(.degrees(-5)).position(x: 220, y: 330)
            }.onAppear { MenuBarPointer.show() }
        }
    }
}

/// Live wrapper: owns the observation, so the stage follows the step even inside views that
/// don't observe the model themselves (the round-3 bug: G/H/I's stage stuck on Welcome).
struct StageView: View {
    @ObservedObject var m = Onboarding.shared
    var body: some View { VariantC().stageImpl.animation(.spring(duration: 0.5), value: m.step) }
}
