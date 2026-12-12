// PROTOTYPE — throwaway (#124), round 3.
// E (steps across the top) and F won round 2. Now: a smaller, *classic* stepper — numbered circles
// joined by straight lines, native-crisp rather than sketched. G/H/I vary where the labels sit and
// how much the stepper says. Body below is E's (C's text column + stage).

import SwiftUI

struct ClassicStepper: View {
    enum Labels { case trailing, below }
    @ObservedObject var m = Onboarding.shared
    var labels: Labels
    var summaries = false
    var circle: CGFloat = 22
    var currentLabelOnly = false
    var lineWidth: CGFloat? = nil

    var body: some View {
        switch labels {
        case .trailing:
            HStack(spacing: 8) {
                ForEach(Step.allCases, id: \.self) { s in
                    Button { go(s) } label: { HStack(spacing: 7) { dot(s); if !currentLabelOnly || s == m.step { title(s) } } }.buttonStyle(.plain)
                    if s != .ready { line(done: s.rawValue < m.step.rawValue).frame(width: lineWidth).frame(minWidth: lineWidth ?? 18, maxWidth: lineWidth ?? 60) }
                }
            }
        case .below:
            HStack(alignment: .top, spacing: 0) {
                ForEach(Step.allCases, id: \.self) { s in
                    VStack(spacing: 6) {
                        HStack(spacing: 0) {
                            line(done: s.rawValue <= m.step.rawValue).opacity(s == .welcome ? 0 : 1)
                            dot(s).padding(.horizontal, 6)
                            line(done: s.rawValue < m.step.rawValue).opacity(s == .ready ? 0 : 1)
                        }
                        title(s)
                        if summaries && s.rawValue < m.step.rawValue {
                            Text(VariantF().summary(s)).font(.system(size: 10)).foregroundStyle(.secondary)
                                .lineLimit(2).multilineTextAlignment(.center).padding(.horizontal, 6)
                                .transition(.opacity)
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .contentShape(Rectangle()).onTapGesture { go(s) }
                }
            }
        }
    }

    func go(_ s: Step) { if s.rawValue < m.step.rawValue { m.step = s } }

    func dot(_ s: Step) -> some View {
        let done = s.rawValue < m.step.rawValue, cur = s == m.step
        return ZStack {
            Circle().fill(done ? Color.accentZ : (cur ? Color.accentZ.opacity(0.12) : .clear))
            Circle().strokeBorder(done || cur ? Color.accentZ : Color.secondary.opacity(0.45), lineWidth: 1.5)
            if done { Image(systemName: "checkmark").font(.system(size: circle * 0.45, weight: .bold)).foregroundStyle(.white) }
            else { Text("\(s.rawValue + 1)").font(.system(size: circle * 0.5, weight: .semibold, design: .rounded)).foregroundStyle(cur ? Color.accentZ : .secondary) }
        }
        .frame(width: circle, height: circle)
        .accessibilityLabel("Step \(s.rawValue + 1), \(s.title)\(done ? ", done" : cur ? ", current" : "")")
    }

    func title(_ s: Step) -> some View {
        let cur = s == m.step, done = s.rawValue < m.step.rawValue
        return Text(s.title).font(.system(size: 12, weight: cur ? .semibold : .regular))
            .foregroundStyle(cur ? Color.primary : (done ? Color.primary.opacity(0.8) : Color.secondary)).lineLimit(1)
    }

    func line(done: Bool) -> some View {
        Rectangle().fill(done ? Color.accentZ : Color.secondary.opacity(0.3)).frame(height: 1.5).frame(maxWidth: .infinity)
    }
}

/// E's body: C's text column + stage.
struct StageBody: View {
    @ObservedObject var m = Onboarding.shared
    var body: some View {
        HStack(spacing: 0) {
            VStack(alignment: .leading) { StageText(); Spacer(); StageFooter() }
                .frame(width: 380).padding(.vertical, 28).padding(.horizontal, 34)
            VariantC().stage.padding(.horizontal, 22).padding(.bottom, 22).padding(.top, 14)
        }
    }
}

// MARK: - G · Stepper in the title bar row, labels beside the circles (toolbar-like)

struct VariantG: View {
    @ObservedObject var m = Onboarding.shared
    @ObservedObject var c = Chrome.shared
    var body: some View {
        VStack(spacing: 0) {
            ClassicStepper(labels: .trailing, circle: 20)
                .padding(.leading, c.lightsMaxX + 22).padding(.trailing, 30)   // clear the traffic lights
                .frame(height: c.headerHeight).frame(maxWidth: .infinity)   // round 4: centre line = the lights' measured centre
                .overlay(alignment: .bottom) { Divider() }
            StageBody()
        }
        .background(Color(nsColor: .windowBackgroundColor))
        .animation(.spring(duration: 0.45), value: m.step)
    }
}

// MARK: - H · Compact band under the title bar, labels below the circles

struct VariantH: View {
    @ObservedObject var m = Onboarding.shared
    var body: some View {
        VStack(spacing: 0) {
            ClassicStepper(labels: .below, circle: 22)
                .frame(maxWidth: 760).padding(.top, 34).padding(.bottom, 14).frame(maxWidth: .infinity)
                .overlay(alignment: .bottom) { Divider() }
            StageBody()
        }
        .background(Color(nsColor: .windowBackgroundColor))
        .animation(.spring(duration: 0.45), value: m.step)
    }
}

// MARK: - I · H plus F's summaries: done steps say what you chose

struct VariantI: View {
    @ObservedObject var m = Onboarding.shared
    var body: some View {
        VStack(spacing: 0) {
            ClassicStepper(labels: .below, summaries: true, circle: 22)
                .frame(maxWidth: 820).padding(.top, 34).padding(.bottom, 12).frame(height: 112, alignment: .top).frame(maxWidth: .infinity)
                .overlay(alignment: .bottom) { Divider() }
            StageBody()
        }
        .background(Color(nsColor: .windowBackgroundColor))
        .animation(.spring(duration: 0.45), value: m.step)
    }
}
