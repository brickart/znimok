import Combine
import Foundation

/// Schedules the Permission Completion auto-close after a delay.
///
/// Backed by the main dispatch queue in production; a manual fake in tests drives the timing
/// deterministically so the auto-close window can be asserted without real waiting.
protocol CompletionScheduler {
    func schedule(after seconds: TimeInterval, _ action: @escaping () -> Void)
}

/// Production `CompletionScheduler` that fires on the main queue after a real delay.
final class DispatchCompletionScheduler: CompletionScheduler {
    func schedule(after seconds: TimeInterval, _ action: @escaping () -> Void) {
        DispatchQueue.main.asyncAfter(deadline: .now() + seconds, execute: action)
    }
}

/// Opens System Settings to the specific privacy pane for a permission row.
protocol PermissionSettingsOpening: AnyObject {
    func openSettings(for kind: PermissionKind)
}

final class NoopPermissionSettingsOpener: PermissionSettingsOpening {
    func openSettings(for kind: PermissionKind) {}
}

/// State for the focused Permission Setup window.
///
/// This is the Permission Setup deep module: it owns the required permission rows, recomputes whether
/// every permission is granted, drives the Permission Completion state, and schedules the auto-close.
/// It has no AppKit/SwiftUI dependency so its contract is unit-testable; the live window, checker, and
/// real timing are wired in `LivePermissionSetup`.
@MainActor
final class PermissionSetupModel: ObservableObject {
    /// Whether Permission Setup is still asking for permissions or has reached completion.
    enum Phase: Equatable {
        /// At least one required permission is missing or still being checked.
        case requesting
        /// Every required permission is granted; the window shows the ready state and auto-closes.
        case completed
    }

    @Published private(set) var rows: [PermissionRow]
    @Published private(set) var phase: Phase

    private let checker: PermissionChecking
    private let scheduler: CompletionScheduler
    private let settingsOpener: PermissionSettingsOpening
    private let autoCloseDelay: TimeInterval
    private let onClose: () -> Void
    private var didScheduleAutoClose = false
    #if DEBUG
    private(set) var isDebugOverrideActive = false
    #endif

    /// Default Permission Completion auto-close delay, inside the PRD's 1.2–1.5s window.
    nonisolated static let defaultAutoCloseDelay: TimeInterval = 1.35

    init(
        checker: PermissionChecking,
        scheduler: CompletionScheduler,
        settingsOpener: PermissionSettingsOpening = NoopPermissionSettingsOpener(),
        autoCloseDelay: TimeInterval = PermissionSetupModel.defaultAutoCloseDelay,
        onClose: @escaping () -> Void
    ) {
        self.checker = checker
        self.scheduler = scheduler
        self.settingsOpener = settingsOpener
        self.autoCloseDelay = autoCloseDelay
        self.onClose = onClose
        self.rows = PermissionKind.allCases.map { PermissionRow(kind: $0, status: checker.status(of: $0)) }
        self.phase = .requesting
        evaluateCompletion()
    }

    var isCompleted: Bool { phase == .completed }

    /// Re-queries every row against the live checker. Called when the window regains focus after the
    /// user visits System Settings, so newly granted permissions flip the window into completion.
    func refresh() {
        #if DEBUG
        guard !isDebugOverrideActive else { return }
        #endif
        for index in rows.indices {
            rows[index].status = checker.status(of: rows[index].kind)
        }
        evaluateCompletion()
    }

    /// The Done action, available in the completed state: closes the window immediately.
    func done() {
        onClose()
    }

    func openSettings(for kind: PermissionKind) {
        settingsOpener.openSettings(for: kind)
    }

    private func status(for kind: PermissionKind) -> PermissionStatus {
        rows.first(where: { $0.kind == kind })?.status ?? .missing
    }

    private func evaluateCompletion() {
        let allGranted = rows.allSatisfy { $0.status == .granted }
        if allGranted {
            phase = .completed
            scheduleAutoCloseIfNeeded()
        } else {
            phase = .requesting
            didScheduleAutoClose = false
        }
    }

    private func updateStatus(_ status: PermissionStatus, for kind: PermissionKind) {
        guard let index = rows.firstIndex(where: { $0.kind == kind }) else { return }
        rows[index].status = status
        evaluateCompletion()
    }

    private func scheduleAutoCloseIfNeeded() {
        guard !didScheduleAutoClose else { return }
        didScheduleAutoClose = true
        scheduler.schedule(after: autoCloseDelay) { [weak self] in
            // Ignore a stale timer: rows may have regressed out of completion before it fired.
            guard let self, self.phase == .completed else { return }
            self.onClose()
        }
    }
}

#if DEBUG
extension PermissionSetupModel {
    /// Devtools: force a single row to a specific status to exercise the checking/missing/granted UI.
    /// Activates the override lock so refresh() won't clobber the forced state.
    func debugSet(_ status: PermissionStatus, for kind: PermissionKind) {
        isDebugOverrideActive = true
        updateStatus(status, for: kind)
    }

    /// Devtools: force every row to granted to exercise the Permission Completion state and auto-close.
    /// Activates the override lock so refresh() won't clobber the forced state.
    func debugForceCompleted() {
        isDebugOverrideActive = true
        for index in rows.indices {
            rows[index].status = .granted
        }
        evaluateCompletion()
    }

    /// Devtools: release the override lock and re-query the live checker.
    func debugReset() {
        isDebugOverrideActive = false
        refresh()
    }
}
#endif
