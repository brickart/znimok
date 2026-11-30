// PROTOTYPE — throwaway (#124).
// Variant B · "Native + doodle": a native macOS window (system type, system buttons, grouped
// rows, dot progress) with the Hand-Drawn identity confined to one big doodle per step in a paper
// band on top. Follows ADR 0013 literally: roughness is paint, chrome stays native. ⇧⌘5 is hidden.

import SwiftUI

struct VariantB: View {
    @ObservedObject var m = Onboarding.shared
    var body: some View {
        VStack(spacing: 0) {
            doodleBand.frame(height: 230).id("band-\(m.step.rawValue)")
                .transition(.opacity)
            VStack(alignment: .leading, spacing: 0) {
                content.id(m.step).transition(m.reduceMotion ? .opacity : .push(from: .trailing))
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                footer
            }.padding(.horizontal, 44).padding(.top, 26).padding(.bottom, 22)
        }
        .background(Color(nsColor: .windowBackgroundColor))
        .animation(.smooth(duration: 0.35), value: m.step)
    }

    // MARK: Doodles — the only hand-drawn part

    var doodleBand: some View {
        ZStack {
            Color.paper
            switch m.step {
            case .welcome: welcomeDoodle
            case .screenRecording: srDoodle
            case .shortcutChoice, .keyTest: keysDoodle
            case .ready: readyDoodle
            }
        }
        .overlay(alignment: .bottom) { Divider() }
    }

    var welcomeDoodle: some View {
        ZStack {
            // a fake "screenshot" with a sketched arrow, box and blurred secret
            RoundedRectangle(cornerRadius: 8).fill(Color(nsColor: .controlBackgroundColor)).frame(width: 300, height: 170)
                .shadow(color: .black.opacity(0.12), radius: 10, y: 4)
            VStack(alignment: .leading, spacing: 8) {
                ForEach(0..<4) { i in RoundedRectangle(cornerRadius: 3).fill(Color.secondary.opacity(0.18)).frame(width: [220, 180, 240, 140][i], height: 9) }
                HStack(spacing: 6) { Text("API_KEY=").font(.system(size: 11, design: .monospaced)); RoundedRectangle(cornerRadius: 3).fill(Color.secondary.opacity(0.45)).frame(width: 110, height: 12).blur(radius: 2.5) }
            }.frame(width: 260, alignment: .leading)
            RoughRect(seed: 5, amp: 2.2, corner: 6).stroke(Color.accentZ, lineWidth: 3).frame(width: 140, height: 30).offset(x: 0, y: 40)
            RoughArrow(from: UnitPoint(x: 0.95, y: 0.15), to: UnitPoint(x: 0.66, y: 0.66), bend: -0.25).stroke(Color.accentZ, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                .frame(width: 440, height: 200)
            Text("this one!").font(.hand(20, .bold)).foregroundStyle(Color.accentZ).rotationEffect(.degrees(-6)).offset(x: 205, y: -78)
        }
    }

    var srDoodle: some View {
        HStack(spacing: 40) {
            ZStack {
                RoughRect(seed: 41, amp: 2, corner: 16).stroke(Color.ink, lineWidth: 2).frame(width: 150, height: 104)
                RoughRect(seed: 42, amp: 1.5, corner: 4).stroke(Color.ink, lineWidth: 2).frame(width: 60, height: 10).offset(y: 64)
                Image(systemName: "eye").font(.system(size: 34, weight: .semibold)).foregroundStyle(Color.accentZ)
            }
            RoughArrow(from: UnitPoint(x: 0, y: 0.5), to: UnitPoint(x: 1, y: 0.5), bend: 0.12).stroke(Color.ink, style: StrokeStyle(lineWidth: 2.4, lineCap: .round)).frame(width: 90, height: 40)
            VStack(alignment: .leading, spacing: 8) {
                HStack { Image(systemName: "scribble").foregroundStyle(Color.accentZ); Text("Znymok").font(.hand(16, .bold)); Spacer()
                    ZStack(alignment: m.screenGranted ? .trailing : .leading) {
                        Capsule().fill(m.screenGranted ? Color.okGreen : Color.secondary.opacity(0.3)).frame(width: 38, height: 22)
                        Circle().fill(.white).frame(width: 18).padding(2)
                    }.animation(.spring, value: m.screenGranted)
                }
                Text("you'll see a switch like this").font(.hand(13)).foregroundStyle(.secondary)
            }.frame(width: 210).padding(14).background { RoughRect(seed: 43, amp: 1.8, corner: 10).stroke(Color.ink.opacity(0.7), lineWidth: 1.6) }
        }
    }

    var keysDoodle: some View {
        HStack(spacing: 50) {
            ForEach(Action.allCases, id: \.self) { a in
                VStack(spacing: 14) {
                    ComboCaps(action: a, size: 54, sketch: true)
                    Text(a == .area ? "an area" : "the whole screen").font(.hand(16)).foregroundStyle(.secondary)
                }
            }
        }
    }

    var readyDoodle: some View {
        ZStack {
            Text("Done! Find me up here").font(.hand(26, .bold)).foregroundStyle(Color.ink).offset(x: -60, y: 20)
            RoughArrow(from: UnitPoint(x: 0.55, y: 0.62), to: UnitPoint(x: 0.92, y: 0.1), bend: 0.3).stroke(Color.accentZ, style: StrokeStyle(lineWidth: 3, lineCap: .round))
        }.onAppear { MenuBarPointer.show() }
    }

    // MARK: Native content

    @ViewBuilder var content: some View {
        switch m.step {
        case .welcome:
            VStack(alignment: .leading, spacing: 8) {
                Text(Copy.promise).font(.system(size: 26, weight: .bold))
                Text(Copy.subPromise).font(.title3).foregroundStyle(.secondary)
                Grid(alignment: .leading, horizontalSpacing: 28, verticalSpacing: 10) {
                    GridRow { beat(0); beat(1) }
                    GridRow { beat(2); beat(3) }
                }.padding(.top, 14)
            }
        case .screenRecording:
            VStack(alignment: .leading, spacing: 10) {
                Text(Copy.srTitle).font(.system(size: 22, weight: .bold))
                Text(Copy.srBody).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 18) {
                    ForEach(Copy.srAssurances, id: \.1) { a in Label(a.1, systemImage: a.0).font(.callout) }
                }.padding(.top, 4)
                SRStatusLine(sketch: false).padding(.top, 10)
                if m.srPhase == .needsRelaunch {
                    HStack { Button("Quit & Reopen") { m.quitAndReopen() }.buttonStyle(.borderedProminent).tint(Color.accentZ)
                        Text("You'll come back on the next step.").font(.callout).foregroundStyle(.secondary) }
                }
            }
        case .shortcutChoice:
            VStack(alignment: .leading, spacing: 12) {
                Text("Which keys take screenshots?").font(.system(size: 22, weight: .bold))
                Picker("", selection: $m.choice) {
                    ForEach(choiceInfos, id: \.choice) { c in
                        VStack(alignment: .leading, spacing: 1) { Text(c.title).fontWeight(.medium); Text(c.detail).font(.caption).foregroundStyle(.secondary) }
                            .tag(c.choice).padding(.vertical, 3)
                    }
                }.pickerStyle(.radioGroup).labelsHidden()
                Group {
                    if m.choice == .replace { SystemRows(sketch: false, showToolbar: false) }
                    if m.choice == .custom { CustomRecorderRows(sketch: false) }
                }
                .padding(12).background(RoundedRectangle(cornerRadius: 8).fill(Color(nsColor: .controlBackgroundColor)))
            }
        case .keyTest:
            VStack(alignment: .leading, spacing: 10) {
                Text("Press each shortcut").font(.system(size: 22, weight: .bold))
                Text("The keys above light up when Znymok hears them. Nothing is captured.").foregroundStyle(.secondary)
                VStack(alignment: .leading, spacing: 30) {
                    ForEach(Action.allCases, id: \.self) { KeyTestRow(action: $0, size: 26, sketch: false) }
                }.padding(.top, 14)
            }
        case .ready:
            VStack(alignment: .leading, spacing: 12) {
                Text("Znymok is ready").font(.system(size: 22, weight: .bold))
                ReadyList(sketch: false)
                Text("Click the Znymok icon in the menu bar for everything else, including Settings.").foregroundStyle(.secondary)
            }
        }
    }

    func beat(_ i: Int) -> some View {
        let b = Copy.welcomeBeats[i]
        return Label { VStack(alignment: .leading) { Text(b.1).fontWeight(.semibold); Text(b.2).font(.callout).foregroundStyle(.secondary) } }
            icon: { Image(systemName: b.0).foregroundStyle(Color.accentZ) }.frame(width: 340, alignment: .leading)
    }

    var footer: some View {
        HStack {
            if m.step != .welcome { Button("Back") { m.back() }.keyboardShortcut(.cancelAction) }
            Spacer()
            HStack(spacing: 7) {
                ForEach(Step.allCases, id: \.self) { s in
                    Capsule().fill(s == m.step ? Color.accentZ : Color.secondary.opacity(0.3)).frame(width: s == m.step ? 18 : 7, height: 7)
                }
            }.animation(.spring, value: m.step)
            Spacer()
            if m.step == .keyTest && !m.canContinue { Button("Skip") { m.step = .ready } }
            Button(m.step == .ready ? "Done" : (m.step == .welcome ? "Get Started" : "Continue")) { m.next() }
                .buttonStyle(.borderedProminent).tint(Color.accentZ).keyboardShortcut(.defaultAction).disabled(!m.canContinue)
        }
    }
}
