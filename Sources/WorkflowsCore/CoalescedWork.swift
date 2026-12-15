import Dispatch
import Foundation

/// Keeps the first requested deadline while more changes arrive. The action
/// reads the latest state when it runs, so continuous events cannot starve it.
@MainActor
public final class CoalescedWork {
    typealias Enqueue = (TimeInterval, DispatchWorkItem) -> Void

    private let delay: TimeInterval
    private let enqueue: Enqueue
    private var pending: DispatchWorkItem?
    private var pendingID: UUID?

    public convenience init(delay: TimeInterval) {
        self.init(delay: delay) { delay, item in
            DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: item)
        }
    }

    // The injected scheduler lets tests advance deadlines without wall-clock
    // sleeps. Production work always runs on the main queue.
    init(delay: TimeInterval, enqueue: @escaping Enqueue) {
        precondition(delay.isFinite && delay >= 0)
        self.delay = delay
        self.enqueue = enqueue
    }

    public func schedule(_ action: @escaping @MainActor () -> Void) {
        guard pending == nil else { return }
        let id = UUID()
        let item = DispatchWorkItem { [weak self] in
            MainActor.assumeIsolated {
                guard let self, self.pendingID == id else { return }
                self.pending = nil
                self.pendingID = nil
                action()
            }
        }
        pendingID = id
        pending = item
        enqueue(delay, item)
    }

    public func cancel() {
        pending?.cancel()
        pending = nil
        pendingID = nil
    }
}
