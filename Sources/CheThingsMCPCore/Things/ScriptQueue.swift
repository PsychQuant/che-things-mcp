import Foundation

/// Gives scripts their turn on the main thread, one at a time in arrival order, and ends the wait of a
/// tool call that gets no turn or no answer in time (issue 8).
///
/// The waits end on another queue, so they end while the main thread is busy. A script that has started
/// cannot be stopped: its caller stops waiting, and the scripts behind it wait on.
enum ScriptQueue {

    struct Limits: Sendable {
        /// Seconds that the scripts of one tool call wait for their turns, all together. As long as one
        /// Apple Event waits for its answer; the longest script measured took 8 s (issue 6).
        var waiting: TimeInterval = 120
        /// Seconds until a script that has started is no longer waited for.
        var running: TimeInterval = 300
    }

    /// What the scripts of one tool call share: the time that is left for waiting. After a script got no
    /// turn or no answer in time, the call starts no other one, so a long batch ends too.
    final class Call: @unchecked Sendable {
        @TaskLocal static var current: Call?

        let limits: Limits
        private let lock = NSLock()
        private var waitingLeft: TimeInterval

        init(limits: Limits = Limits()) {
            self.limits = limits
            waitingLeft = limits.waiting
        }

        var waiting: TimeInterval { lock.withLock { waitingLeft } }

        func waited(_ seconds: TimeInterval) {
            lock.withLock { waitingLeft = max(0, waitingLeft - seconds) }
        }

        func startNoOther() {
            lock.withLock { waitingLeft = 0 }
        }
    }

    /// Runs `work` on the main thread when its turn comes and returns its result. When the task is
    /// cancelled before that, `work` never runs.
    static func run(call: Call = Call.current ?? Call(),
                    _ work: @escaping @Sendable () -> Result<String, ThingsError>) async throws -> String {
        try Task.checkCancellation()
        let waiting = call.waiting
        guard waiting > 0 else { throw ThingsError.notStarted }
        let turn = Turn()
        do {
            return try await withTaskCancellationHandler {
                try await withCheckedThrowingContinuation { continuation in
                    turn.begin(continuation)
                    let queued = DispatchTime.now()
                    DispatchQueue.main.async {
                        guard turn.start() else { return }
                        call.waited(TimeInterval(DispatchTime.now().uptimeNanoseconds - queued.uptimeNanoseconds) / 1e9)
                        DispatchQueue.global().asyncAfter(deadline: .now() + call.limits.running) {
                            turn.end(.running, with: .failure(ThingsError.resultUnknown))
                        }
                        turn.end(.running, with: work().mapError { $0 as Error })
                    }
                    DispatchQueue.global().asyncAfter(deadline: queued + waiting) {
                        turn.end(.waiting, with: .failure(ThingsError.notStarted))
                    }
                }
            } onCancel: {
                turn.end(.waiting, with: .failure(CancellationError()))
            }
        } catch let error as ThingsError where error == .notStarted || error == .resultUnknown {
            call.startNoOther()
            throw error
        }
    }

    /// One script from the queue to its result. Whoever ends it first decides what the caller gets.
    private final class Turn: @unchecked Sendable {
        enum State { case waiting, running, over }

        private let lock = NSLock()
        private var state = State.waiting
        private var continuation: CheckedContinuation<String, Error>?

        func begin(_ continuation: CheckedContinuation<String, Error>) {
            let cancelled = lock.withLock {
                if state == .waiting { self.continuation = continuation }
                return state == .over
            }
            if cancelled { continuation.resume(throwing: CancellationError()) }
        }

        /// False when nobody waits for it any more; then it must not run.
        func start() -> Bool {
            lock.withLock {
                guard state == .waiting else { return false }
                state = .running
                return true
            }
        }

        /// Ends the turn when it is still in `expected`; does nothing otherwise.
        func end(_ expected: State, with result: Result<String, Error>) {
            let waiter: CheckedContinuation<String, Error>? = lock.withLock {
                guard state == expected else { return nil }
                state = .over
                defer { continuation = nil }
                return continuation
            }
            waiter?.resume(with: result)
        }
    }
}
