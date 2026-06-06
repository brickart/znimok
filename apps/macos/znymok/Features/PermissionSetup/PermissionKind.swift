import Foundation

/// A required macOS permission that Znymok must hold before Region Capture can run.
///
/// The MVP gates capture on Screen Recording (needed to read screen pixels) and Accessibility
/// (needed to register the global Screenshot Shortcut). Permission Setup shows one row per kind.
enum PermissionKind: String, CaseIterable, Identifiable {
    case screenRecording
    case accessibility

    var id: String { rawValue }

    /// Short row title shown in Permission Setup.
    var title: String {
        switch self {
        case .screenRecording: return "Screen Recording"
        case .accessibility: return "Accessibility"
        }
    }

    /// One-line explanation of why Znymok needs this permission.
    var explanation: String {
        switch self {
        case .screenRecording:
            return "Znymok captures a region of your screen, which macOS protects behind Screen Recording access."
        case .accessibility:
            return "Znymok registers a global screenshot shortcut, which needs Accessibility access."
        }
    }

    var setupActionTitle: String {
        switch self {
        case .screenRecording: return "Set up Screen Recording"
        case .accessibility: return "Set up Accessibility"
        }
    }

    var setupDescription: String {
        switch self {
        case .screenRecording:
            return "Allow your screen to be captured when you take a screenshot."
        case .accessibility:
            return "Allow Znymok to listen for your global screenshot shortcut."
        }
    }

    var systemImageName: String {
        switch self {
        case .screenRecording: return "display"
        case .accessibility: return "cursorarrow.click"
        }
    }
}

/// The live status of a single required permission, as shown in a Permission Setup row.
enum PermissionStatus: Equatable {
    /// Znymok is still querying macOS for the current status.
    case checking
    /// The permission has not been granted; capture stays gated.
    case missing
    case granted
}

/// One row in Permission Setup: a required permission paired with its current status.
struct PermissionRow: Identifiable, Equatable {
    let kind: PermissionKind
    var status: PermissionStatus

    var id: PermissionKind { kind }
    var title: String { kind.title }
    var explanation: String { kind.explanation }
    var setupActionTitle: String { kind.setupActionTitle }
    var setupDescription: String { kind.setupDescription }
    var systemImageName: String { kind.systemImageName }
}

/// Reports the current status of a required permission.
///
/// Backed by macOS preflight APIs in production (`LivePermissionChecker`); faked in tests. The
/// capture gate and the Permission Setup window both read status through this seam.
protocol PermissionChecking: AnyObject {
    func status(of kind: PermissionKind) -> PermissionStatus
}

extension PermissionKind {
    var systemSettingsURL: URL? {
        switch self {
        case .screenRecording:
            return URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture")
        case .accessibility:
            return URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")
        }
    }
}
