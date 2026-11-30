// PROTOTYPE — throwaway (#124).
// Variant A · "Sketchbook": everything on paper. Numbered hand-drawn step rail on the left, one big
// Playpen Sans headline per step, sketched buttons. Goes furthest past ADR 0013 ("chrome stays
// native") — on purpose, to see if Onboarding may be the one place the identity owns the chrome.

import SwiftUI

struct VariantA: View {
    @ObservedObject var m = Onboarding.shared
    var body: some View {
        HStack(spacing: 0) {
            rail.frame(width: 230)
            Rectangle().fill(Color.ink.opacity(0.08)).frame(width: 1).padding(.vertical, 40)
            VStack(alignment: .leading, spacing: 0) {
                content.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                    .padding(.horizontal, 56).padding(.top, 56)
                    .id(m.step)
                    .transition(m.reduceMotion ? .opacity : .asymmetric(insertion: .move(edge: .trailing).combined(with: .opacity), removal: .opacity))
                footer.padding(.horizontal, 56).padding(.bottom, 30)
            }
        }
        .background(Color.paper)
        .animation(.spring(duration: 0.45), value: m.step)
    }

    var rail: some View {
        VStack(alignment: .leading, spacing: 22) {
            HStack(spacing: 8) {
                Image(systemName: "scribble").font(.system(size: 20, weight: .bold)).foregroundStyle(Color.accentZ)
                Text("Znymok").font(.hand(22, .bold))
            }.padding(.bottom, 18)
            ForEach(Step.allCases, id: \.self) { s in
                let done = s.rawValue < m.step.rawValue, cur = s == m.step
                Button { if done { m.step = s } } label: {
                    HStack(spacing: 12) {
                        ZStack {
                            RoughEllipse(seed: UInt64(s.rawValue) + 9).fill(cur ? Color.accentZ : .clear)
                            RoughEllipse(seed: UInt64(s.rawValue) + 19).stroke(Color.ink.opacity(cur || done ? 0.9 : 0.3), lineWidth: 1.5)
                            if done { Image(systemName: "checkmark").font(.system(size: 11, weight: .heavy)) }
                            else { Text("\(s.rawValue + 1)").font(.hand(13, .bold)).foregroundStyle(cur ? .white : Color.ink.opacity(0.5)) }
                        }.frame(width: 28, height: 28)
                        Text(s.title).font(.hand(16, cur ? .bold : .regular)).foregroundStyle(cur || done ? Color.ink : Color.ink.opacity(0.45))
                    }
                }.buttonStyle(.plain).allowsHitTesting(done)
            }
            Spacer()
            Text("Everything stays on your Mac.").font(.hand(12)).foregroundStyle(.secondary)
        }
        .padding(.leading, 34).padding(.top, 44).padding(.bottom, 30)
    }

    @ViewBuilder var content: some View {
        switch m.step {
        case .welcome: welcome
        case .screenRecording: screenRecording
        case .shortcutChoice: shortcutChoice
        case .keyTest: keyTest
        case .ready: ready
        }
    }

    func headline(_ t: String) -> some View { Text(t).font(.hand(38, .bold)).foregroundStyle(Color.ink) }

    var welcome: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text(Copy.promise).font(.hand(42, .bold)).marker()
            Text(Copy.subPromise).font(.hand(20)).foregroundStyle(.secondary)
            HStack(alignment: .top, spacing: 26) {
                ForEach(Array(Copy.welcomeBeats.enumerated()), id: \.offset) { i, b in
                    VStack(alignment: .leading, spacing: 10) {
                        ZStack {
                            RoughRect(seed: UInt64(i) + 60, amp: 2, corner: 14).fill(Color.marker.opacity(0.18))
                            RoughRect(seed: UInt64(i) + 70, amp: 2, corner: 14).stroke(Color.ink.opacity(0.8), lineWidth: 1.6)
                            Image(systemName: b.0).font(.system(size: 30, weight: .semibold)).foregroundStyle(Color.accentZ)
                        }.frame(width: 120, height: 92).rotationEffect(.degrees(Double(i % 2 == 0 ? -1.5 : 1.2)))
                        Text(b.1).font(.hand(17, .bold))
                        Text(b.2).font(.hand(13)).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                    }.frame(width: 150, alignment: .leading)
                }
            }.padding(.top, 26)
        }
    }

    var screenRecording: some View {
        VStack(alignment: .leading, spacing: 18) {
            headline(Copy.srTitle)
            Text(Copy.srBody).font(.hand(17)).foregroundStyle(.secondary).frame(maxWidth: 560, alignment: .leading)
            VStack(alignment: .leading, spacing: 12) {
                ForEach(Copy.srAssurances, id: \.1) { a in
                    HStack(spacing: 12) {
                        Image(systemName: a.0).frame(width: 22).foregroundStyle(Color.accentZ)
                        Text(a.1).font(.hand(16))
                    }
                }
            }
            .padding(22)
            .background { RoughRect(seed: 88, amp: 2, corner: 14).stroke(Color.ink.opacity(0.6), style: StrokeStyle(lineWidth: 1.4, dash: [6, 4])) }
            .padding(.top, 6)
            SRStatusLine(sketch: true).padding(.top, 6)
            if m.srPhase == .needsRelaunch {
                SketchButton(title: "Quit & Reopen") { m.quitAndReopen() }
                Text("You'll land right back here, on the next step.").font(.hand(13)).foregroundStyle(.secondary)
            }
        }
    }

    var shortcutChoice: some View {
        VStack(alignment: .leading, spacing: 16) {
            headline("Which keys take screenshots?")
            VStack(alignment: .leading, spacing: 12) {
                ForEach(Array(choiceInfos.enumerated()), id: \.offset) { i, c in
                    let sel = m.choice == c.choice
                    Button { m.choice = c.choice } label: {
                        VStack(alignment: .leading, spacing: 10) {
                            HStack(spacing: 12) {
                                ZStack {
                                    RoughEllipse(seed: UInt64(i) + 100).stroke(Color.ink, lineWidth: 1.5)
                                    if sel { RoughEllipse(seed: UInt64(i) + 110).fill(Color.accentZ).padding(5) }
                                }.frame(width: 20, height: 20)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(c.title).font(.hand(18, .bold))
                                    Text(c.detail).font(.hand(13)).foregroundStyle(.secondary)
                                }
                                Spacer()
                                if c.choice == .replace { Text("recommended").font(.hand(11, .semibold)).marker() }
                            }
                            if sel && c.choice == .replace { SystemRows(sketch: true, showToolbar: true).padding(.leading, 32) }
                            if sel && c.choice == .custom { CustomRecorderRows(sketch: true).padding(.leading, 32) }
                        }
                        .padding(16).contentShape(Rectangle())
                        .background { if sel { RoughRect(seed: UInt64(i) + 120, amp: 2, corner: 12).fill(Color.marker.opacity(0.12)) } }
                        .overlay { RoughRect(seed: UInt64(i) + 130, amp: 2, corner: 12).stroke(Color.ink.opacity(sel ? 0.85 : 0.25), lineWidth: sel ? 1.8 : 1.2) }
                    }.buttonStyle(.plain)
                }
            }
        }
    }

    var keyTest: some View {
        VStack(alignment: .leading, spacing: 18) {
            headline("Try them")
            Text("Press each shortcut. Nothing gets captured here, the keys just light up.").font(.hand(17)).foregroundStyle(.secondary)
            VStack(alignment: .leading, spacing: 40) {
                ForEach(Action.allCases, id: \.self) { KeyTestRow(action: $0, size: 58, sketch: true) }
            }.padding(.top, 30)
        }
    }

    var ready: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("You're set.").font(.hand(44, .bold)).marker()
            ReadyList(sketch: true).padding(.top, 8)
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: "menubar.arrow.up.rectangle").font(.system(size: 22)).foregroundStyle(Color.accentZ)
                Text("Znymok lives in your menu bar, top right. Look for the arrow.").font(.hand(17))
            }.padding(.top, 24)
        }
        .onAppear { MenuBarPointer.show() }
    }

    var footer: some View {
        HStack {
            FooterHint(key: "esc", text: m.step == .welcome ? "Close" : "Back")
            Spacer()
            if m.step == .keyTest && !m.canContinue { Button("Skip for now") { m.step = .ready }.buttonStyle(.link).padding(.trailing, 14) }
            FooterHint(key: "↩", text: "").padding(.trailing, 4)
            SketchButton(title: primaryTitle, enabled: m.canContinue) { m.next() }
        }
    }
    var primaryTitle: String {
        switch m.step {
        case .welcome: "Get started"
        case .ready: "Done"
        default: "Continue"
        }
    }
}
