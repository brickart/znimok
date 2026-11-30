// PROTOTYPE — throwaway (#124). Step content pieces the variants compose. Copy and live rows are
// shared; layout, hierarchy and styling belong to each variant.

import SwiftUI

enum Copy {
    static let promise = "Screenshots that explain themselves."
    static let subPromise = "Sketch it, hide the secrets, paste."
    static let welcomeBeats: [(String, String, String)] = [
        ("viewfinder", "Capture", "Drag over anything on screen."),
        ("scribble.variable", "Sketch", "Arrows, boxes and notes that look drawn by hand."),
        ("eye.slash", "Hide the secrets", "Passwords and keys get blurred for you, on your Mac."),
        ("doc.on.clipboard", "Paste", "It's already copied. Drop it into Slack, a ticket, a doc."),
    ]
    static let srTitle = "Let Znymok see your screen"
    static let srBody = "macOS asks every screenshot app for Screen Recording. Znymok uses it only to take the screenshots you ask for."
    static let srAssurances: [(String, String)] = [
        ("hand.tap", "You start every capture"),
        ("lock.laptopcomputer", "Nothing leaves your Mac"),
        ("speaker.slash", "No audio, no video"),
        ("gearshape", "Change it any time in System Settings"),
    ]
}

// MARK: - Screen Recording status (shared logic, styled by caller)

enum SRPhase { case explain, waiting, needsRelaunch, granted }
extension Onboarding {
    var srPhase: SRPhase {
        if screenGranted { return .granted }
        if needsRelaunch { return .needsRelaunch }
        return requestedOnce ? .waiting : .explain
    }
}

struct SRStatusLine: View {
    @ObservedObject var m = Onboarding.shared
    var sketch: Bool
    var body: some View {
        HStack(spacing: 10) {
            switch m.srPhase {
            case .explain: EmptyView()
            case .waiting:
                ProgressView().controlSize(.small)
                Text("Waiting for you to turn on Znymok in System Settings…").font(f(14))
            case .needsRelaunch:
                Image(systemName: "arrow.clockwise.circle.fill").foregroundStyle(Color.accentZ)
                Text("Turned on. macOS applies it once Znymok reopens.").font(f(14, .semibold))
            case .granted:
                Image(systemName: "checkmark.circle.fill").foregroundStyle(Color.okGreen)
                Text("Screen Recording is on.").font(f(14, .semibold))
            }
        }
        .animation(.easeInOut, value: m.srPhase)
    }
    func f(_ s: CGFloat, _ w: Font.Weight = .regular) -> Font { sketch ? .hand(s, w) : .system(size: s, weight: w) }
}

// MARK: - Shortcut Choice pieces

struct ChoiceInfo { let choice: Choice; let title: String; let detail: String }
let choiceInfos = [
    ChoiceInfo(choice: .replace, title: "Replace macOS Screenshots", detail: "⇧⌘4 for an area, ⇧⌘3 for the full screen. You switch the macOS ones off once."),
    ChoiceInfo(choice: .alternative, title: "Use ⇧⌘1 and ⇧⌘2", detail: "Keeps the macOS shortcuts as they are. Nothing to change."),
    ChoiceInfo(choice: .custom, title: "Custom", detail: "Pick your own keys."),
]

/// One live row per system shortcut that is still on (or off). `showToolbar` decides whether ⇧⌘5
/// appears greyed out as "coming soon" — one of the open look questions.
struct SystemRows: View {
    @ObservedObject var m = Onboarding.shared
    var sketch: Bool
    var showToolbar: Bool
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(watchedSystem.filter { $0.id != "toolbar" || showToolbar }) { s in
                let isToolbar = s.id == "toolbar"
                let on = m.systemOn[s.id] ?? false
                HStack(spacing: 10) {
                    HStack(spacing: 4) { ForEach(s.combo.capLabels, id: \.self) { KeyCap(label: $0, size: 22, sketch: sketch, dim: isToolbar) } }
                        .frame(width: 92, alignment: .leading)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(s.name).font(sketch ? .hand(13) : .system(size: 12)).foregroundStyle(isToolbar ? .secondary : .primary)
                        if isToolbar {
                            Text("Stays with macOS. Znymok's own capture toolbar is coming soon.").font(.system(size: 11)).foregroundStyle(.secondary)
                        }
                    }
                    Spacer()
                    if isToolbar {
                        Text("soon").font(.system(size: 10, weight: .semibold)).padding(.horizontal, 6).padding(.vertical, 2)
                            .background(Capsule().fill(Color.secondary.opacity(0.15)))
                    } else if !m.symbolicReadable {
                        Text("can't check").font(.system(size: 11)).foregroundStyle(.secondary)
                    } else {
                        Label(on ? "Still on in macOS" : "Off — Znymok has it", systemImage: on ? "exclamationmark.circle.fill" : "checkmark.circle.fill")
                            .font(.system(size: 11, weight: .semibold)).foregroundStyle(on ? Color.accentZ : Color.okGreen)
                            .contentTransition(.symbolEffect(.replace))
                    }
                }
            }
            if watchedSystem.contains(where: { $0.id != "toolbar" && (m.systemOn[$0.id] ?? false) }) {
                HStack(spacing: 8) {
                    Text("System Settings → Keyboard → Keyboard Shortcuts → Screenshots, then untick the two rows above.")
                        .font(.system(size: 11)).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 8)
                    Button("Open Keyboard Shortcuts") { m.openKeyboardShortcuts() }.controlSize(.small)
                }.padding(.top, 2)
            }
        }
        .animation(.easeInOut, value: m.systemOn)
    }
}

struct CustomRecorderRows: View {
    @ObservedObject var m = Onboarding.shared
    var sketch: Bool
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(Action.allCases, id: \.self) { a in
                HStack {
                    Text(a.name).font(sketch ? .hand(13) : .system(size: 12)).frame(width: 140, alignment: .leading)
                    if m.recording == a {
                        Text("Press keys… (esc to cancel)").font(.system(size: 12)).foregroundStyle(Color.accentZ)
                    } else {
                        HStack(spacing: 4) { ForEach(m.custom[a]!.capLabels, id: \.self) { KeyCap(label: $0, size: 22, sketch: sketch) } }
                    }
                    Spacer()
                    Button(m.recording == a ? "Cancel" : "Record") { m.recording == a ? m.stopRecording() : m.record(a) }.controlSize(.small)
                }
            }
        }
    }
}

// MARK: - Key Test pieces

struct KeyTestRow: View {
    @ObservedObject var m = Onboarding.shared
    var action: Action
    var size: CGFloat
    var sketch: Bool
    var body: some View {
        HStack(spacing: 18) {
            ZStack {
                if sketch { RoughEllipse(seed: UInt64(action.hotkeyID) + 40).stroke(Color.ink.opacity(0.7), lineWidth: 1.5) }
                else { Circle().strokeBorder(Color.secondary.opacity(0.4)) }
                if m.tested.contains(action) {
                    Image(systemName: "checkmark").font(.system(size: 13, weight: .heavy)).foregroundStyle(Color.okGreen)
                        .transition(.scale.combined(with: .opacity))
                }
            }.frame(width: 24, height: 24)
            Text(action.name).font(sketch ? .hand(17, m.tested.contains(action) ? .regular : .semibold) : .system(size: 15, weight: m.tested.contains(action) ? .regular : .semibold))
                .foregroundStyle(m.tested.contains(action) ? .secondary : .primary)
                .frame(width: 190, alignment: .leading)
            ComboCaps(action: action, size: size, sketch: sketch)
            Spacer(minLength: 0)
        }
        .overlay(alignment: .bottomLeading) {
            if m.blockedBySystem(action) && !m.tested.contains(action) {
                Text("macOS still answers \(m.active[action]!.display). Switch it off in Keyboard Shortcuts first.")
                    .font(.system(size: 11)).foregroundStyle(Color.accentZ).offset(x: 42, y: 16)
            }
        }
    }
}

struct ReadyList: View {
    @ObservedObject var m = Onboarding.shared
    var sketch: Bool
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(Action.allCases, id: \.self) { a in
                HStack(spacing: 12) {
                    HStack(spacing: 4) { ForEach(m.active[a]!.capLabels, id: \.self) { KeyCap(label: $0, size: 26, sketch: sketch) } }
                        .frame(width: 120, alignment: .leading)
                    Text(a.name).font(sketch ? .hand(16) : .system(size: 14))
                }
            }
        }
    }
}
