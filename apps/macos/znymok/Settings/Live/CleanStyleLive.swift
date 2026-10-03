import Combine
import Foundation

/// The one app-wide **Clean Style** preference, live (ADR 0004 — the shell around the pure
/// `CleanStyleStore`): the Settings Window's toggle writes it, and `changes` carries every new
/// state to the open Temporary Editor, so flipping it restyles the canvas, the inline text field
/// and the next export immediately — no relaunch, no reopen. The coordinator owns the single
/// instance.
@MainActor
final class CleanStyleLive: CleanStyleService {
    private let store: CleanStyleStore
    private let subject: CurrentValueSubject<Bool, Never>

    init(defaults: UserDefaults = .standard) {
        let store = CleanStyleStore(defaults: defaults)
        self.store = store
        self.subject = CurrentValueSubject(store.isOn)
    }

    var isOn: Bool { subject.value }

    /// The current state on subscription, then every change.
    var changes: AnyPublisher<Bool, Never> { subject.eraseToAnyPublisher() }

    func setOn(_ on: Bool) {
        store.setOn(on)
        subject.send(on)
    }
}
