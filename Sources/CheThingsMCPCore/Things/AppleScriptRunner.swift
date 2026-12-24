import Foundation

/// Runs AppleScript source with `NSAppleScript` and maps its errors to `ThingsError`.
/// Every tool in `ThingsManager` goes through `run(_:)`.
enum AppleScriptRunner {

    /// Runs `source` on the main thread and returns its result.
    ///
    /// Apple documents `NSAppleScript` as a class that "must be used only from the main thread
    /// of an application" (Threading Programming Guide, Thread Safety Summary). It used to run on
    /// a background queue; in the issue 5 experiment 4 of 5 runs of the same script then stalled
    /// for 120 s or more (2 returned -1712), while every main-thread run finished in 1-4 s. That
    /// is an empirical result on one machine; the mechanism is not fully established (a stall did
    /// not occur on the old build while another script was in flight).
    ///
    /// The main thread is free here: `main.swift` awaits the server at top level, and the stdio
    /// transport does not use the main actor, so protocol messages (`ping`, `tools/list`) are
    /// answered while a script runs. Tool calls, however, run one at a time in arrival order: a
    /// long script delays every later call, writes included (measured: `get_tags` waited 37.6 s
    /// behind a 40.6 s `search_todos`). This is a trade-off against the stalls; see issue 8.
    ///
    /// A host that embeds `CheThingsMCPCore` must keep the main queue serviced (run loop,
    /// `dispatchMain()` or an async top-level `await`); otherwise this never resumes.
    ///
    /// `isThingsInstalled` is asked only after an error whose number a missing Things 3 shares with
    /// other script errors; tests replace it.
    static func run(_ source: String,
                    isThingsInstalled: @escaping @Sendable () -> Bool = { AutomationProbe.isInstalled() }) async throws -> String {
        try await withCheckedThrowingContinuation { continuation in
            DispatchQueue.main.async {
                continuation.resume(with: execute(source, isThingsInstalled).mapError { $0 as Error })
            }
        }
    }

    /// Executes `source` synchronously on the calling thread. Private so that `run(_:)`, which
    /// puts it on the main thread, stays the only way in (issue 5).
    private static func execute(_ source: String, _ isThingsInstalled: () -> Bool) -> Result<String, ThingsError> {
        guard let appleScript = NSAppleScript(source: source) else {
            return .failure(.scriptError("Failed to create AppleScript"))
        }

        var error: NSDictionary?
        let result = appleScript.executeAndReturnError(&error)

        if let error = error {
            let errorMessage = error[NSAppleScript.errorMessage] as? String ?? "Unknown error"
            let errorNumber = error[NSAppleScript.errorNumber] as? Int
            if let authError = ThingsError.authorizationError(
                errorNumber: errorNumber,
                message: errorMessage,
                binaryPath: AutomationSetup.currentBinaryPath()) {
                return .failure(authError)
            }
            if let unavailable = ThingsError.unavailableError(
                errorNumber: errorNumber, message: errorMessage, isInstalled: isThingsInstalled) {
                return .failure(unavailable)
            }
            return .failure(.scriptError(errorMessage))
        }

        return output(of: result)
    }

    /// The result of a script as text. A list, which must hold records (each a list of texts), becomes the
    /// fields and records that the parsers of `ThingsManager` read; any other result is its text, or "".
    private static func output(of result: NSAppleEventDescriptor) -> Result<String, ThingsError> {
        guard result.descriptorType == typeAEList else { return .success(result.stringValue ?? "") }
        var output = ""
        for record in items(of: result) {
            guard record.descriptorType == typeAEList else { return .failure(unreadable) }
            let fields = items(of: record).compactMap(text(of:))
            guard fields.count == record.numberOfItems else { return .failure(unreadable) }
            output += fields.joined(separator: AppleScriptText.fieldSeparator) + AppleScriptText.recordSeparator
        }
        return .success(output)
    }

    private static let unreadable = ThingsError.scriptError("The script returned a record that is not a list of texts")

    private static func items(of list: NSAppleEventDescriptor) -> [NSAppleEventDescriptor] {
        (0..<list.numberOfItems).compactMap { list.atIndex($0 + 1) }
    }

    /// The text of a value, without the characters that separate fields and records (issue 23), or nil
    /// when the value is not text. Decoded here because `stringValue` leaves out U+FEFF at the start.
    private static func text(of value: NSAppleEventDescriptor) -> String? {
        guard value.descriptorType == typeUnicodeText else { return nil }
        let units = value.data.withUnsafeBytes { bytes in
            stride(from: 0, to: bytes.count - 1, by: 2).map { bytes.loadUnaligned(fromByteOffset: $0, as: UInt16.self) }
        }
        return AppleScriptText.withoutSeparators(String(decoding: units, as: UTF16.self))
    }
}
