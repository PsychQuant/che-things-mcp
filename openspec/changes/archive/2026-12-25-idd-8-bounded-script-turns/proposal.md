## Problem

Every script runs on the main thread, one after the other. A tool call waits for the ones in front of it, and for its own answer, without a limit. A call that the client cancelled still runs. An Apple Event that times out is reported as a plain script error, although Things 3 may still make the change.

## Root Cause

`AppleScriptRunner.run` puts the script on the main queue and waits for its result. Nothing else ends that wait.

## Proposed Solution

A queue between the runner and the main thread ends the wait of a call from another thread: after 120 seconds without a turn, and 300 seconds after the start. The two errors say whether the script had started. A cancelled script that has not started never runs. After such an error or a cancelled script, the call starts no other script.

## Non-Goals

- Running `NSAppleScript` on another thread; that was the cause of #5.
- Stopping a script that has started.
- What happens to waiting scripts when the client closes standard input.

## Success Criteria

- With work that stands in for a script and keeps the main thread busy, each error comes while the main thread is still busy, and a script whose call ended before its turn never runs.

## Impact

- Affected specs: script-turns (new), things-unavailable-errors
- Affected code:
  - New: Sources/CheThingsMCPCore/Things/ScriptQueue.swift, Tests/CheThingsMCPTests/ScriptQueueTests.swift
  - Modified: Sources/CheThingsMCPCore/Things/AppleScriptRunner.swift, Sources/CheThingsMCPCore/Things/ThingsManager.swift, Sources/CheThingsMCPCore/Server.swift, Tests/CheThingsMCPTests/AppleScriptRunnerTests.swift, Tests/CheThingsMCPTests/ThingsUnavailableErrorTests.swift, README.md, CHANGELOG.md, docs/applescript-reference.md
  - Removed: (none)
