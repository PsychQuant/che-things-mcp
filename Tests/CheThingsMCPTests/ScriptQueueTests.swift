import Foundation
import CheMCPKit
import XCTest
@testable import CheThingsMCPCore

/// How long a tool call waits for its scripts (issue 8). Work that waits on a semaphore stands in for a
/// slow script, so nothing here runs AppleScript or reaches Things 3.
final class ScriptQueueTests: XCTestCase {

    /// Work that occupies the main thread until `release()`, and what is known about it from outside.
    private final class SlowScript: @unchecked Sendable {
        private let lock = NSLock()
        private let gate = DispatchSemaphore(value: 0)
        private var runs = 0, ends = 0

        var started: Int { lock.withLock { runs } }
        var finished: Int { lock.withLock { ends } }

        func release() { gate.signal() }

        func run() -> Result<String, ThingsError> {
            lock.withLock { runs += 1 }
            _ = gate.wait(timeout: .now() + 20)  // so that a failing test ends too
            lock.withLock { ends += 1 }
            return .success("slow")
        }
    }

    private final class Log: @unchecked Sendable {
        private let lock = NSLock()
        private var lines: [String] = []
        var all: [String] { lock.withLock { lines } }
        func add(_ line: String) { lock.withLock { lines.append(line) } }
    }

    private func call(waiting: TimeInterval = 20, running: TimeInterval = 20) -> ScriptQueue.Call {
        ScriptQueue.Call(limits: .init(waiting: waiting, running: running))
    }

    /// Does not use the main thread, which is busy in these tests.
    private func wait(for condition: () -> Bool, line: UInt = #line) async throws {
        for _ in 0..<1000 where !condition() { try await Task.sleep(nanoseconds: 10_000_000) }
        XCTAssertTrue(condition(), "did not happen in time", line: line)
    }

    /// Starts a script that keeps the main thread busy, and returns when it runs.
    private func occupyMainThread() async throws -> (script: SlowScript, result: Task<String, Error>) {
        let script = SlowScript(), own = call()
        let result = Task { try await ScriptQueue.run(call: own) { script.run() } }
        try await wait(for: { script.started == 1 })
        return (script, result)
    }

    private func error(_ body: () async throws -> String) async -> Error? {
        do { return XCTFailure("no error: \(try await body())") } catch { return error }
    }

    private struct XCTFailure: Error { let message: String; init(_ message: String) { self.message = message } }

    // MARK: - Turns

    // spectra-scenario: script-turns / Several scripts are waiting / the order of the calls
    func testScriptsRunOneAtATimeInArrivalOrderOnTheMainThread() async throws {
        let (slow, first) = try await occupyMainThread()
        let log = Log()
        var tasks: [Task<String, Error>] = []
        for number in 1...5 {
            let own = call()
            tasks.append(Task {
                log.add("queued")
                return try await ScriptQueue.run(call: own) {
                    log.add("\(number) \(Thread.isMainThread) \(slow.finished)")
                    return .success("\(number)")
                }
            })
            try await wait(for: { log.all.count == number })
            try await Task.sleep(nanoseconds: 100_000_000)  // "queued" comes just before the script is queued
        }
        slow.release()
        for (index, task) in tasks.enumerated() {
            let result = try await task.value
            XCTAssertEqual(result, "\(index + 1)")
        }
        let last = try await first.value
        XCTAssertEqual(last, "slow")
        XCTAssertEqual(log.all.filter { $0 != "queued" }, (1...5).map { "\($0) true 1" })
    }

    // MARK: - Waiting for a turn

    // spectra-scenario: script-turns / A script gets no turn in time / a call behind a slow one
    func testAScriptThatGetsNoTurnInTimeNeverRuns() async throws {
        let (slow, first) = try await occupyMainThread()
        let log = Log(), short = call(waiting: 0.2)
        let failure = await error { try await ScriptQueue.run(call: short) { log.add("ran"); return .success("") } }
        XCTAssertEqual(failure as? ThingsError, .notStarted)
        XCTAssertEqual(slow.finished, 0, "the error has to come while the main thread is still busy")
        slow.release()
        _ = try await first.value
        let next = try await ScriptQueue.run(call: call()) { .success("next") }
        XCTAssertEqual(next, "next")
        XCTAssertEqual(log.all, [])
    }

    // spectra-scenario: script-turns / A script gets no turn in time / the scripts of one call wait together
    func testTheScriptsOfACallShareTheirWaitingTime() async throws {
        let (slow, first) = try await occupyMainThread()
        let shared = call(waiting: 10)
        let second = Task { try await ScriptQueue.run(call: shared) { .success("second") } }
        try await Task.sleep(nanoseconds: 1_000_000_000)
        slow.release()
        _ = try await (first.value, second.value)
        XCTAssertLessThan(shared.waiting, 9.8)
        XCTAssertGreaterThan(shared.waiting, 0)
    }

    // spectra-scenario: script-turns / A script gets no turn in time / a later script has only the time that is left
    func testALaterScriptDoesNotGetTheWaitingTimeAgain() async throws {
        let (slow, first) = try await occupyMainThread()
        let log = Log(), shared = call(waiting: 30)
        shared.waited(29.8)  // as the scripts before it did
        let failure = await error { try await ScriptQueue.run(call: shared) { log.add("ran"); return .success("") } }
        XCTAssertEqual(failure as? ThingsError, .notStarted)
        XCTAssertEqual(slow.finished, 0, "with 30 seconds the slow script would have ended before")
        slow.release()
        _ = try await first.value
        _ = try await ScriptQueue.run(call: call()) { .success("") }
        XCTAssertEqual(log.all, [])
    }

    // MARK: - Waiting for an answer

    // spectra-scenario: script-turns / A started script gets no answer in time / a change that is made later
    func testAStartedScriptIsNotReportedAsNotDone() async throws {
        let slow = SlowScript(), short = call(running: 0.2)
        let failure = await error { try await ScriptQueue.run(call: short) { slow.run() } }
        XCTAssertEqual(failure as? ThingsError, .resultUnknown)
        XCTAssertEqual([slow.started, slow.finished], [1, 0])
        slow.release()
        let next = try await ScriptQueue.run(call: call()) { .success("next") }
        XCTAssertEqual(next, "next")
        XCTAssertEqual(slow.finished, 1)
    }

    func testTheTwoErrorsSayWhetherAnythingWasDone() throws {
        let notStarted = try XCTUnwrap(ThingsError.notStarted.errorDescription)
        XCTAssertTrue(notStarted.contains("Not started, and nothing was done: Things 3 was busy or did not answer in time"), notStarted)
        let unknown = try XCTUnwrap(ThingsError.resultUnknown.errorDescription)
        XCTAssertTrue(unknown.contains("had already started") && unknown.contains("may have been made"), unknown)
        XCTAssertFalse(unknown.contains("nothing was done"), unknown)
    }

    // MARK: - Cancelled calls

    // spectra-scenario: script-turns / The client cancels a call / before its script starts
    func testACancelledScriptThatHasNotStartedNeverRuns() async throws {
        let (slow, first) = try await occupyMainThread()
        let log = Log(), own = call()
        let cancelled = Task { try await ScriptQueue.run(call: own) { log.add("ran"); return .success("") } }
        try await Task.sleep(nanoseconds: 100_000_000)
        cancelled.cancel()
        let failure = await error { try await cancelled.value }
        XCTAssertTrue(failure is CancellationError, "\(String(describing: failure))")
        XCTAssertEqual(slow.finished, 0, "a cancelled call does not wait for its turn")
        slow.release()
        _ = try await first.value
        _ = try await ScriptQueue.run(call: call()) { .success("") }
        XCTAssertEqual(log.all, [])
    }

    // spectra-scenario: script-turns / The client cancels a call / after its script has started
    func testCancellingDoesNotStopAScriptThatHasStarted() async throws {
        let (slow, running) = try await occupyMainThread()
        running.cancel()
        try await Task.sleep(nanoseconds: 100_000_000)
        slow.release()
        let result = try await running.value
        XCTAssertEqual(result, "slow")
    }

    // MARK: - Tool calls

    private static let ids = ["ExampleToDoId000000001", "ExampleToDoId000000002", "ExampleToDoId000000003"]

    /// A server whose scripts are replaced by `slow`.
    private func server(_ slow: SlowScript) async throws -> CheThingsMCPServer {
        try await CheThingsMCPServer(thingsManager: ThingsManager(
            runScript: { _ in try await ScriptQueue.run { slow.run() } }, openURL: { _ in XCTFail("no URL") }))
    }

    private static func completeBatch() -> CallTool.Parameters {
        .init(name: "complete_todos_batch", arguments: ["ids": .array(ids.map { .string($0) })])
    }

    private func batchErrors(_ result: CallTool.Result) throws -> [String] {
        guard case .text(let text, _, _) = try XCTUnwrap(result.content.first) else { return [] }
        let object = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(text.utf8)) as? [String: Any])
        return try XCTUnwrap(object["results"] as? [[String: Any]]).map { $0["error"] as? String ?? "done" }
    }

    // spectra-scenario: script-turns / A batch loses its turn / the first item gets no answer
    func testABatchStopsAfterAnItemWithoutAnAnswer() async throws {
        let slow = SlowScript()
        let result = try await server(slow).answer(Self.completeBatch(), limits: .init(waiting: 20, running: 0.2))
        slow.release()
        let notStarted = ThingsError.notStarted.localizedDescription
        XCTAssertEqual(try batchErrors(result), [ThingsError.resultUnknown.localizedDescription, notStarted, notStarted])
        _ = try await ScriptQueue.run(call: call()) { .success("") }
        XCTAssertEqual(slow.started, 1)
    }

    // spectra-scenario: script-turns / A batch loses its turn / no item gets a turn
    func testABatchWithoutATurnWaitsOnlyOnce() async throws {
        let (busy, first) = try await occupyMainThread()
        let slow = SlowScript(), begin = Date()
        let result = try await server(slow).answer(Self.completeBatch(), limits: .init(waiting: 1, running: 20))
        XCTAssertLessThan(Date().timeIntervalSince(begin), 2.5)
        XCTAssertEqual(try batchErrors(result), Array(repeating: ThingsError.notStarted.localizedDescription, count: 3))
        busy.release()
        _ = try await first.value
        _ = try await ScriptQueue.run(call: call()) { .success("") }
        XCTAssertEqual(slow.started, 0)
    }

    // spectra-scenario: script-turns / The client cancels a call / a batch that is running
    func testACancelledBatchStartsNoOtherItemAndGetsNoReply() async throws {
        let slow = SlowScript(), server = try await server(slow)
        let batch = Task { try await server.answer(Self.completeBatch()).content.count.description }
        try await wait(for: { slow.started == 1 })
        batch.cancel()
        slow.release()
        let failure = await error { try await batch.value }
        XCTAssertTrue(failure is CancellationError, "\(String(describing: failure))")
        _ = try await ScriptQueue.run(call: call()) { .success("") }
        XCTAssertEqual(slow.started, 1)
    }
}
