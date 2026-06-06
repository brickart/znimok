import XCTest
@testable import Znymok

@MainActor
final class PermissionSetupTests: XCTestCase {
    private final class CheckerStub: PermissionChecking {
        var statuses: [PermissionKind: PermissionStatus]
        init(default defaultStatus: PermissionStatus = .granted) {
            statuses = Dictionary(uniqueKeysWithValues: PermissionKind.allCases.map { ($0, defaultStatus) })
        }
        func status(of kind: PermissionKind) -> PermissionStatus { statuses[kind] ?? .missing }
        func grantAll() {
            for kind in PermissionKind.allCases { statuses[kind] = .granted }
        }
    }

    private final class ManualScheduler: CompletionScheduler {
        private(set) var delays: [TimeInterval] = []
        private var actions: [() -> Void] = []
        func schedule(after seconds: TimeInterval, _ action: @escaping () -> Void) {
            delays.append(seconds)
            actions.append(action)
        }
        func fireAll() {
            let pending = actions
            actions = []
            pending.forEach { $0() }
        }
    }

    private final class SettingsOpenerSpy: PermissionSettingsOpening {
        private(set) var openedKinds: [PermissionKind] = []
        func openSettings(for kind: PermissionKind) {
            openedKinds.append(kind)
        }
    }

    private func makeModel(
        checker: CheckerStub,
        scheduler: ManualScheduler = ManualScheduler(),
        settingsOpener: PermissionSettingsOpening = NoopPermissionSettingsOpener(),
        autoCloseDelay: TimeInterval = PermissionSetupModel.defaultAutoCloseDelay,
        onClose: @escaping () -> Void = {}
    ) -> PermissionSetupModel {
        PermissionSetupModel(
            checker: checker,
            scheduler: scheduler,
            settingsOpener: settingsOpener,
            autoCloseDelay: autoCloseDelay,
            onClose: onClose
        )
    }

    func test_init_withMissingPermission_isRequesting() {
        let model = makeModel(checker: CheckerStub(default: .missing))
        XCTAssertEqual(model.phase, .requesting)
        XCTAssertFalse(model.isCompleted)
    }

    func test_init_reflectsCheckerStatusPerRow() {
        let checker = CheckerStub(default: .missing)
        checker.statuses[.screenRecording] = .granted
        let model = makeModel(checker: checker)
        XCTAssertEqual(model.rows.first(where: { $0.kind == .screenRecording })?.status, .granted)
        XCTAssertEqual(model.rows.first(where: { $0.kind == .accessibility })?.status, .missing)
    }

    func test_allGranted_entersCompletedPhase() {
        let model = makeModel(checker: CheckerStub(default: .granted))
        XCTAssertEqual(model.phase, .completed)
        XCTAssertTrue(model.isCompleted)
    }

    func test_completed_schedulesAutoCloseWithinPRDWindow() {
        let scheduler = ManualScheduler()
        let model = makeModel(checker: CheckerStub(default: .granted), scheduler: scheduler)
        XCTAssertEqual(scheduler.delays.count, 1)
        let delay = scheduler.delays[0]
        XCTAssertGreaterThanOrEqual(delay, 1.2)
        XCTAssertLessThanOrEqual(delay, 1.5)
        XCTAssertTrue(model.isCompleted)
    }

    func test_autoClose_invokesOnCloseWhenTimerFires() {
        let scheduler = ManualScheduler()
        var closeCount = 0
        let model = makeModel(checker: CheckerStub(default: .granted), scheduler: scheduler) { closeCount += 1 }
        XCTAssertEqual(closeCount, 0)
        scheduler.fireAll()
        XCTAssertEqual(closeCount, 1)
        XCTAssertTrue(model.isCompleted)
    }

    func test_done_invokesOnCloseImmediately() {
        var closeCount = 0
        let model = makeModel(checker: CheckerStub(default: .granted)) { closeCount += 1 }
        model.done()
        XCTAssertEqual(closeCount, 1)
    }

    func test_openSettings_routesSelectedPermissionToOpener() {
        let opener = SettingsOpenerSpy()
        let model = makeModel(checker: CheckerStub(default: .missing), settingsOpener: opener)
        model.openSettings(for: .screenRecording)
        XCTAssertEqual(opener.openedKinds, [.screenRecording])
    }

    func test_refresh_picksUpNewlyGrantedPermissionsAndCompletes() {
        let checker = CheckerStub(default: .missing)
        let scheduler = ManualScheduler()
        let model = makeModel(checker: checker, scheduler: scheduler)
        XCTAssertEqual(model.phase, .requesting)
        checker.grantAll()
        model.refresh()
        XCTAssertEqual(model.phase, .completed)
        XCTAssertEqual(scheduler.delays.count, 1)
    }

    func test_completed_doesNotRescheduleAutoCloseOnRepeatRefresh() {
        let scheduler = ManualScheduler()
        let model = makeModel(checker: CheckerStub(default: .granted), scheduler: scheduler)
        model.refresh()
        model.refresh()
        XCTAssertEqual(scheduler.delays.count, 1)
    }

    func test_autoClose_doesNotFireIfRowsRegressedBeforeTimer() {
        // A scheduled timer must not close the window if permissions regressed out of completion first.
        let checker = CheckerStub(default: .granted)
        let scheduler = ManualScheduler()
        var closeCount = 0
        let model = makeModel(checker: checker, scheduler: scheduler) { closeCount += 1 }
        checker.statuses[.screenRecording] = .missing
        model.refresh()
        scheduler.fireAll()
        XCTAssertEqual(closeCount, 0)
        XCTAssertEqual(model.phase, .requesting)
    }

    #if DEBUG
    func test_debugSet_blocksRefreshFromOverridingForcedState() {
        let checker = CheckerStub(default: .missing)
        let model = makeModel(checker: checker)
        model.debugSet(.granted, for: .screenRecording)
        XCTAssertTrue(model.isDebugOverrideActive)
        model.refresh()
        XCTAssertEqual(model.rows.first(where: { $0.kind == .screenRecording })?.status, .granted)
    }

    func test_debugForceCompleted_blocksRefreshFromReverting() {
        let checker = CheckerStub(default: .missing)
        let scheduler = ManualScheduler()
        let model = makeModel(checker: checker, scheduler: scheduler)
        model.debugForceCompleted()
        XCTAssertTrue(model.isDebugOverrideActive)
        model.refresh()
        XCTAssertEqual(model.phase, .completed)
    }

    func test_debugReset_clearsOverrideAndRestoresLiveCheckerState() {
        let checker = CheckerStub(default: .missing)
        let model = makeModel(checker: checker)
        model.debugSet(.granted, for: .screenRecording)
        XCTAssertTrue(model.isDebugOverrideActive)
        model.debugReset()
        XCTAssertFalse(model.isDebugOverrideActive)
        XCTAssertEqual(model.rows.first(where: { $0.kind == .screenRecording })?.status, .missing)
    }

    func test_debugForceCompleted_grantsAllRowsAndCompletes() {
        let model = makeModel(checker: CheckerStub(default: .missing))
        model.debugForceCompleted()
        XCTAssertTrue(model.rows.allSatisfy { $0.status == .granted })
        XCTAssertEqual(model.phase, .completed)
    }

    func test_debugSet_forcesIndividualRowStatus() {
        let model = makeModel(checker: CheckerStub(default: .missing))
        model.debugSet(.checking, for: .screenRecording)
        XCTAssertEqual(model.rows.first(where: { $0.kind == .screenRecording })?.status, .checking)
        XCTAssertEqual(model.phase, .requesting)
    }

    func test_debugSet_grantingEveryRowReachesCompletion() {
        let model = makeModel(checker: CheckerStub(default: .missing))
        for kind in PermissionKind.allCases {
            model.debugSet(.granted, for: kind)
        }
        XCTAssertEqual(model.phase, .completed)
    }
    #endif
}
