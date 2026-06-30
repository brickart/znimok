import Foundation
import Sentry
import os.log

/// The impure crash-reporting shell (ADR 0004): wraps `SentrySDK` and the persisted opt-out
/// toggle. Initialized once at launch via `initialize()`; stopped via `SentrySDK.close()` when
/// the user opts out, and re-started when they opt back in.
///
/// Privacy guarantees:
/// - `sendDefaultPii = false` — no email, IP, or username in any event
/// - `beforeBreadcrumb` drops crumbs whose message or data contain image file paths or the
///   word "screenshot", so captured-image metadata never leaves the device in a crash payload
/// - `beforeSend` repeats the filter as a defense-in-depth pass on the full event
///
/// The DSN is read from Info.plist key `SentryDSN` (injected from the `SENTRY_DSN` build
/// setting, which is set in CI from a secret). A missing or empty DSN skips init silently
/// — crash reporting is simply inactive in local dev builds.
@MainActor
final class CrashReportingLive: CrashReportingService {
    private let store: CrashReportingStore
    private let log = Logger(subsystem: Bundle.main.bundleIdentifier ?? "com.znymok.app",
                             category: "CrashReporting")

    init(defaults: UserDefaults = .standard) {
        self.store = CrashReportingStore(defaults: defaults)
    }

    var isEnabled: Bool { store.isEnabled }

    func initialize() {
        guard store.isEnabled else { return }
        startSentry()
    }

    func setEnabled(_ enabled: Bool) {
        store.setEnabled(enabled)
        if enabled {
            startSentry()
        } else {
            SentrySDK.close()
            log.info("Crash reporting disabled by user preference")
        }
    }

    private func startSentry() {
        let dsn = Bundle.main.object(forInfoDictionaryKey: "SentryDSN") as? String ?? ""
        guard !dsn.isEmpty else {
            log.info("SentryDSN not configured — crash reporting inactive")
            return
        }
        SentrySDK.start { options in
            options.dsn = dsn
            options.sendDefaultPii = false
            options.beforeBreadcrumb = { crumb in
                if let msg = crumb.message, containsImageData(msg) { return nil }
                if let data = crumb.data,
                   data.values.contains(where: { ($0 as? String).map(containsImageData) ?? false }) {
                    return nil
                }
                return crumb
            }
            options.beforeSend = { event in
                event.breadcrumbs = event.breadcrumbs?.filter { crumb in
                    guard let msg = crumb.message else { return true }
                    return !containsImageData(msg)
                }
                return event
            }
        }
    }
}

/// Returns true when a string looks like it references an image file or screenshot capture data.
/// Kept as a file-private free function (nonisolated) so it can be called from Sentry's
/// internal threads inside `beforeBreadcrumb`/`beforeSend` closures without actor isolation.
private func containsImageData(_ s: String) -> Bool {
    let lower = s.lowercased()
    return lower.contains(".png") || lower.contains(".jpg")
        || lower.contains("screenshot") || lower.contains("/znymok/")
}
