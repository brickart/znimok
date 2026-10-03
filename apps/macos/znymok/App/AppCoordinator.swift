import AppKit
import Combine
import os.log

/// Composition root that wires each feature's `Live` implementation into its `Core`
/// protocol (ADR 0004). Features talk only through `Core` protocols; the coordinator is
/// the one place that knows about the concrete `Live*` types.
///
/// In Layer 1 Phase 3 this wires Triggers + the capture gate: it starts the global Cmd+Shift+1
/// monitor (`ShortcutsLive`) and routes both that hotkey and the menu's **Take Screenshot** item
/// through the pure `CaptureGate`, so permission handling is identical regardless of trigger. A
/// missing permission re-shows Permission Setup (PRD User Story 13); with everything granted the
/// gate's `proceed` path captures the selected region (`CaptureLive`) and opens it in the
/// Temporary Editor (Layer 3).
@MainActor
final class AppCoordinator {
    private let permissions: PermissionsService = PermissionsLive()
    private let shortcuts: ShortcutMonitor
    private let capture: ScreenCapture = CaptureLive()
    private let export: EditorExportService = EditorExportLive()
    private let shortcutStore: ShortcutStore
    private let crashReporting: CrashReportingService = CrashReportingLive()
    private let autoUpdate: AutoUpdateService = AutoUpdateLive()
    /// The one live **Clean Style** preference: the Settings toggle writes it, the open editor
    /// follows it as a rendering.
    private let cleanStyle = CleanStyleLive()

    /// The current Screenshot Shortcut, loaded from the store at launch (the Cmd+Shift+1 default is
    /// used only when nothing is stored). When the Shortcut Recorder commits a change the coordinator
    /// mediates it: persist via `shortcutStore`, live-apply via `ShortcutMonitor.update(to:)`, and
    /// update this so the next Settings open shows the new combo.
    private var currentShortcut: Shortcut

    /// Retained while open so the window outlives `start()`; released when the user closes it.
    private var permissionSetup: PermissionSetupWindowController?

    /// The Settings window, retained while open. The coordinator owns a single instance and reuses it
    /// (`present()` brings it forward), so opening Settings again never spawns a duplicate window.
    private var settings: SettingsWindowController?

    /// Load the persisted Screenshot Shortcut (falling back to the Cmd+Shift+1 default) and bind the
    /// global hotkey monitor to it, so the configured combo is the one that triggers a capture.
    init() {
        let store = ShortcutStoreLive()
        let shortcut = store.load() ?? .captureDefault
        self.shortcutStore = store
        self.currentShortcut = shortcut
        self.shortcuts = ShortcutsLive(shortcut: shortcut)
    }

    /// The Temporary Editor for the latest capture, retained while open. Held so a new capture can
    /// replace the previous editor (Editor Replacement) rather than stacking windows.
    private var editor: TemporaryEditorWindowController?

    /// The interactive Capture Overlay, retained for the whole selection session and released when
    /// the gesture resolves (commit or cancel), so a second trigger can't stack a second overlay.
    private var regionOverlay: RegionOverlayWindowController?

    /// True for the **entire overlay session** — held from presenting the overlay through the
    /// commit's capture (or a cancel), so the gate drops a second trigger while a selection is in
    /// progress (`CaptureGate` `.ignore`) rather than stacking overlays.
    private var captureInFlight = false

    private let log = Logger(subsystem: Bundle.main.bundleIdentifier ?? "com.znymok.app",
                             category: "Capture")

    /// Wires feature `Live` impls into their `Core` protocols: initializes crash reporting,
    /// starts the global hotkey monitor, and shows Permission Setup if a required permission is missing.
    func start() {
        crashReporting.initialize()
        autoUpdate.start()
        shortcuts.start { [weak self] in self?.requestCapture() }
        Task { await showPermissionSetupIfNeeded() }
    }

    /// Action for the menu's **Take Screenshot** item — the always-available trigger that works
    /// even before the Accessibility permission lets the hotkey deliver events.
    func takeScreenshot() {
        requestCapture()
    }

    /// Show the Settings window — the action behind the **Settings…** menu item and ⌘,. Opening it
    /// again reuses the existing window (brought frontmost) rather than spawning a duplicate; closing
    /// it releases the controller so the next open re-centers a fresh window.
    func openSettings() {
        if settings == nil {
            let controller = SettingsWindowController(
                launchAtLogin: LaunchAtLoginLive(),
                crashReporting: crashReporting,
                autoUpdate: autoUpdate,
                cleanStyle: cleanStyle,
                shortcut: currentShortcut,
                onShortcutChange: { [weak self] shortcut in self?.applyShortcut(shortcut) }
            )
            controller.onWindowClose = { [weak self] in self?.settings = nil }
            settings = controller
        }
        settings?.present()
    }

    /// Mediate a shortcut chosen in the Shortcut Recorder: persist it, live-restart the global hotkey
    /// so it triggers without relaunch, and remember it for the next Settings open. The Settings UI
    /// never touches `Shortcuts`/`ShortcutStore` directly — this composition root owns the wiring.
    private func applyShortcut(_ shortcut: Shortcut) {
        currentShortcut = shortcut
        shortcutStore.save(shortcut)
        shortcuts.update(to: shortcut)
    }

    /// The single capture entry point both triggers (hotkey + menu) flow through, so the gate sees
    /// every request identically.
    private func requestCapture() {
        Task { await routeCapture() }
    }

    /// Read the current permission state, then let the pure `CaptureGate` decide: proceed, re-show
    /// Permission Setup, or drop the trigger.
    private func routeCapture() async {
        let permissionsComplete = await currentSetupState().isComplete
        switch CaptureGate.decide(permissionsComplete: permissionsComplete,
                                  captureInFlight: captureInFlight) {
        case .ignore:
            return
        case .routeToSetup:
            presentPermissionSetup()
        case .proceed:
            presentRegionOverlay()
        }
    }

    /// Present the interactive Capture Overlay on the active display — the display containing the
    /// cursor — instead of capturing immediately. `captureInFlight` is raised here and held for the
    /// whole session (present → commit/cancel), so a second trigger while the overlay is up is
    /// dropped by the gate (`.ignore`) rather than stacking a second overlay.
    private func presentRegionOverlay() {
        guard regionOverlay == nil, let screen = activeScreen() else { return }
        captureInFlight = true
        let controller = RegionOverlayWindowController(screen: screen)
        controller.onCommit = { [weak self] selection in self?.commitRegion(selection) }
        controller.onCancel = { [weak self] in self?.dismissRegionOverlay() }
        regionOverlay = controller
        controller.present()
    }

    /// A valid drag committed — capture exactly that region while the overlay is still up, excluding
    /// the overlay's own window so its chrome (crosshair/badge/dim) never bakes into the shot, then
    /// tear the overlay down and open the result in the Temporary Editor.
    private func commitRegion(_ selection: RegionSelection) {
        let excluded = regionOverlay?.overlayWindowID.map { [$0] } ?? []
        Task { [weak self] in
            defer { self?.dismissRegionOverlay() }
            do {
                guard let captured = try await self?.capture.captureRegion(
                    selection, excludingWindowIDs: excluded) else { return }
                self?.presentEditor(captured)
            } catch {
                self?.log.error("Region capture failed: \(error.localizedDescription, privacy: .public)")
            }
        }
    }

    /// Tear down the overlay and clear `captureInFlight`, ending the session so the next trigger
    /// works. Reached on commit completion and (Slice 3 hardens the rest) a silent cancel.
    private func dismissRegionOverlay() {
        regionOverlay?.dismiss()
        regionOverlay = nil
        captureInFlight = false
    }

    /// The display containing the cursor (the active display), or the main screen as a fallback.
    private func activeScreen() -> NSScreen? {
        NSScreen.screens.first { NSMouseInRect(NSEvent.mouseLocation, $0.frame, false) } ?? NSScreen.main
    }

    /// Open the freshly captured image in the Temporary Editor, replacing any previous editor only now
    /// that the new capture has succeeded (Editor Replacement) so a cancelled capture left the old one
    /// intact. Opening it flips the Dock icon on via the `Activation` rule.
    private func presentEditor(_ captured: CapturedImage) {
        editor?.close()
        let rendering = cleanStyle.changes
            .map(RoughStroke.Rendering.init(cleanStyle:))
            .eraseToAnyPublisher()
        let controller = TemporaryEditorWindowController(captured: captured, export: export,
                                                         rendering: rendering)
        controller.onWindowClose = { [weak self] in self?.editor = nil }
        editor = controller
        controller.present()
    }

    /// Present the Permission Setup window only when permissions aren't complete — a permission is
    /// missing, or Screen Recording reads granted but the capture-probe says it needs a relaunch
    /// (PRD User Stories 5, 10).
    private func showPermissionSetupIfNeeded() async {
        guard await currentSetupState().shouldPresent else { return }
        presentPermissionSetup()
    }

    /// The live Permission Setup state: current grants plus the capture-probe (only run once Screen
    /// Recording reads granted, since the probe is meaningless otherwise).
    private func currentSetupState() async -> PermissionSetupState {
        let grants = permissions.currentGrants()
        let probe = grants.screenRecording ? await permissions.probeCapture() : .notRun
        return PermissionSetupState(grants: grants, captureProbe: probe)
    }

    private func presentPermissionSetup() {
        if permissionSetup == nil {
            let controller = PermissionSetupWindowController(service: permissions)
            controller.onWindowClose = { [weak self] in self?.permissionSetup = nil }
            permissionSetup = controller
        }
        permissionSetup?.present()
    }
}
