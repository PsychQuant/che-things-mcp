## Problem

An explicit `due_date` or `when` is stored as a wrong date when the macOS region is not US-style, for example 18 October 2017 for `2027-04-12` (issue 7).

## Root Cause

The server hands AppleScript the text `date "2027-04-12"`, which AppleScript reads by the region format. The step that reads the input also misreads some forms without an error, and text that is no date is passed on unchanged.

## Proposed Solution

Read the input into year, month and day by fixed rules, refuse what has no single reading, and build the AppleScript date from the three numbers. No date text reaches AppleScript.

## Non-Goals

- The format of the dates the read tools return.
- Reminders and times of day: a time after the date is ignored, as before.

## Success Criteria

- The generated script for a date is the same in every region and time zone.
- Input that has no single reading gives an error before any script runs.

## Impact

- Affected specs: explicit-dates
- Affected code:
  - Modified: Sources/CheThingsMCPCore/Things/ThingsManager.swift, Sources/CheThingsMCPCore/Server.swift, Tests/CheThingsMCPTests/ScriptLiteralTests.swift, Tests/CheThingsMCPTests/ScriptInterpolationGuardTests.swift, Tests/CheThingsMCPTests/ScriptCompileTests.swift, docs/applescript-reference.md, CHANGELOG.md
  - New: Sources/CheThingsMCPCore/Things/AppleScriptDate.swift, Tests/CheThingsMCPTests/AppleScriptDateTests.swift
  - Removed: (none)
