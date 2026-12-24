## Problem

When Things 3 is not installed or not running, the tools are meant to say so. They return a raw AppleScript error instead (issue 10).

## Root Cause

`AppleScriptRunner.execute` searches the error message for English text. The message is localized, and even in English it is written with a typographic apostrophe that the search text does not have. A missing application gives a third error, a script that does not compile, which was not mapped at all.

## Proposed Solution

Decide by the AppleScript error number. The numbers that a missing application shares with ordinary script errors count only when macOS finds no application with the Things 3 bundle id. The English text is read only when an error has no number.

## Non-Goals

- Starting Things 3, or asking for the Automation permission.
- Translating messages.

## Success Criteria

- Each number gives the same error whatever the language of the message.
- A user who has Things 3 is never told that it is not installed.

## Impact

- Affected specs: things-unavailable-errors
- Affected code:
  - Modified: Sources/CheThingsMCPCore/Things/AppleScriptRunner.swift, Sources/CheThingsMCPCore/Things/ThingsManager.swift, Sources/CheThingsMCPCore/Authorization/AutomationAuthorization.swift, Tests/CheThingsMCPTests/AppleScriptRunnerTests.swift, CHANGELOG.md
  - New: Tests/CheThingsMCPTests/ThingsUnavailableErrorTests.swift
  - Removed: (none)
