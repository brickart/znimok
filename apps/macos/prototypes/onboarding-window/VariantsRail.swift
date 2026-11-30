// PROTOTYPE — throwaway (#124), round 2.
// Base: C (Stage) won; add A's step rail so every step is visible on one screen. The open question
// is *where the rail lives*, so D/E/F each place it differently. They reuse C's stage and column
// content verbatim — only the rail and the layout change.

import SwiftUI

// MARK: - A's rail, extracted (vertical or horizontal)

struct StepRail: View {
    @ObservedObject var m = Onboarding.shared
    var horizontal = false
    var body: some View {
        if horizontal {
            HStack(spacing: 0) {
                ForEach(Step.allCases, id: \.self) { s in
                    VStack(spacing: 8) { dot(s); label(s, size: 14) }.frame(width: 130)
                    if s != .ready {
                        RoughRect(seed: UInt64(s.rawValue) + 300, amp: 0.6, corner: 0)
                            .stroke(Color.ink.opacity(s.rawValue < m.step.rawValue ? 0.8 : 0.2), lineWidth: 1.4)
                            .frame(height: 3).frame(maxWidth: 90).offset(y: -13)
                    }
                }
            }
        } else {
            VStack(alignment: .leading, spacing: 22) {
                ForEach(Step.allCases, id: \.self) { s in HStack(spacing: 12) { dot(s); label(s, size: 16) } }
            }
        }
    }

    func dot(_ s: Step) -> some View {
        let done = s.rawValue < m.step.rawValue, cur = s == m.step
        return Button { if done { m.step = s } } label: {
            ZStack {
                RoughEllipse(seed: UInt64(s.rawValue) + 9).fill(cur ? Color.accentZ : .clear)
                RoughEllipse(seed: UInt64(s.rawValue) + 19).stroke(Color.ink.opacity(cur || done ? 0.9 : 0.3), lineWidth: 1.5)
                if done { Image(systemName: "checkmark").font(.system(size: 11, weight: .heavy)) }
                else { Text("\(s.rawValue + 1)").font(.hand(13, .bold)).foregroundStyle(cur ? .white : Color.ink.opacity(0.5)) }
            }.frame(width: 28, height: 28)
        }.buttonStyle(.plain).allowsHitTesting(done).help(done ? "Go back to \(s.title)" : s.title)
    }
    func label(_ s: Step, size: CGFloat) -> some View {
        let done = s.rawValue < m.step.rawValue, cur = s == m.step
        return Text(s.title).font(.hand(size, cur ? .bold : .regular))
            .foregroundStyle(cur || done ? Color.ink : Color.ink.opacity(0.45))
            .onTapGesture { if done { m.step = s } }
    }
}

/// C's footer, shared by D/E/F.
struct StageFooter: View {
    @ObservedObject var m = Onboarding.shared
    var body: some View {
        HStack {
            FooterHint(key: "esc", text: m.step == .welcome ? "close" : "back", sketch: false)
            Spacer()
            if m.step == .keyTest && !m.canContinue { Button("Skip") { m.step = .ready }.buttonStyle(.link) }
            Button(m.step == .ready ? "Done" : "Continue") { m.next() }
                .buttonStyle(.borderedProminent).tint(Color.accentZ).controlSize(.large).disabled(!m.canContinue)
        }
    }
}

/// C's column text without the "STEP n OF 5" eyebrow (the rail says it now).
struct StageText: View {
    @ObservedObject var m = Onboarding.shared
    var titleSize: CGFloat = 30
    var body: some View {
        let c = VariantC()
        VStack(alignment: .leading, spacing: 0) {
            Text(c.title).font(.hand(titleSize, .bold)).fixedSize(horizontal: false, vertical: true)
            Text(c.subtitle).font(.system(size: 13)).foregroundStyle(.secondary).padding(.top, 8).fixedSize(horizontal: false, vertical: true)
            VStack(alignment: .leading, spacing: 4) { c.tasks }.padding(.top, 22)
        }
    }
}

// MARK: - D · Three columns: rail | text | stage

struct VariantD: View {
    @ObservedObject var m = Onboarding.shared
    var body: some View {
        HStack(spacing: 0) {
            VStack(alignment: .leading) {
                HStack(spacing: 8) {
                    Image(systemName: "scribble").font(.system(size: 18, weight: .bold)).foregroundStyle(Color.accentZ)
                    Text("Znymok").font(.hand(20, .bold))
                }.padding(.bottom, 34)
                StepRail()
                Spacer()
            }
            .padding(.leading, 30).padding(.top, 40).frame(width: 210, alignment: .leading)
            .frame(maxHeight: .infinity).background(Color.paper)
            Rectangle().fill(Color.ink.opacity(0.08)).frame(width: 1)
            VStack(alignment: .leading) { StageText(titleSize: 28); Spacer(); StageFooter() }
                .frame(width: 340).padding(.vertical, 40).padding(.horizontal, 30)
            VariantC().stage.padding(22)
        }
        .background(Color(nsColor: .windowBackgroundColor))
        .animation(.spring(duration: 0.5), value: m.step)
    }
}

// MARK: - E · Rail across the top, then text | stage

struct VariantE: View {
    @ObservedObject var m = Onboarding.shared
    var body: some View {
        VStack(spacing: 0) {
            StepRail(horizontal: true).padding(.top, 34).padding(.bottom, 18).frame(maxWidth: .infinity)
                .background(Color.paper)
                .overlay(alignment: .bottom) { Rectangle().fill(Color.ink.opacity(0.08)).frame(height: 1) }
            HStack(spacing: 0) {
                VStack(alignment: .leading) { StageText(); Spacer(); StageFooter() }
                    .frame(width: 380).padding(.vertical, 32).padding(.horizontal, 34)
                VariantC().stage.padding(22)
            }
        }
        .background(Color(nsColor: .windowBackgroundColor))
        .animation(.spring(duration: 0.5), value: m.step)
    }
}

// MARK: - F · The rail *is* the column: the current step opens in place, done steps keep a summary

struct VariantF: View {
    @ObservedObject var m = Onboarding.shared
    var body: some View {
        HStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 0) {
                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        ForEach(Step.allCases, id: \.self) { s in item(s) }
                    }.padding(.top, 4)
                }.scrollIndicators(.never)
                StageFooter().padding(.top, 12)
            }
            .frame(width: 410).padding(.vertical, 34).padding(.horizontal, 30)
            VariantC().stage.padding(22)
        }
        .background(Color(nsColor: .windowBackgroundColor))
        .animation(.spring(duration: 0.45), value: m.step)
    }

    @ViewBuilder func item(_ s: Step) -> some View {
        let cur = s == m.step, done = s.rawValue < m.step.rawValue
        let rail = StepRail()
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                rail.dot(s).alignmentGuide(.firstTextBaseline) { $0[VerticalAlignment.center] + 6 }
                VStack(alignment: .leading, spacing: 2) {
                    Text(cur ? VariantC().title : s.title).font(.hand(cur ? 26 : 16, cur ? .bold : .regular))
                        .foregroundStyle(cur || done ? Color.ink : Color.ink.opacity(0.45))
                        .fixedSize(horizontal: false, vertical: true)
                    if done { Text(summary(s)).font(.system(size: 11)).foregroundStyle(.secondary) }
                }
                Spacer(minLength: 0)
            }
            .contentShape(Rectangle()).onTapGesture { if done { m.step = s } }
            if cur {
                VStack(alignment: .leading, spacing: 0) {
                    Text(VariantC().subtitle).font(.system(size: 13)).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                    VStack(alignment: .leading, spacing: 4) { VariantC().tasks }.padding(.top, 14)
                }
                .padding(.leading, 40).padding(.top, 8)
                .transition(m.reduceMotion ? .opacity : .opacity.combined(with: .move(edge: .top)))
            }
        }
        .padding(.vertical, cur ? 12 : 0).padding(.horizontal, cur ? 12 : 0)
        .background { if cur { RoughRect(seed: 400, amp: 1.6, corner: 12).fill(Color.paper) } }
        .padding(.horizontal, cur ? -12 : 0)
    }

    func summary(_ s: Step) -> String {
        switch s {
        case .welcome: "Capture, sketch, hide secrets, paste"
        case .screenRecording: m.screenGranted ? "On" : "Skipped. Znymok asks again when you capture"
        case .shortcutChoice: Action.allCases.map { "\(m.active[$0]!.display) \($0 == .area ? "area" : "full")" }.joined(separator: " · ")
        case .keyTest: m.tested.count == Action.allCases.count ? "Both shortcuts heard" : "Skipped"
        case .ready: ""
        }
    }
}
