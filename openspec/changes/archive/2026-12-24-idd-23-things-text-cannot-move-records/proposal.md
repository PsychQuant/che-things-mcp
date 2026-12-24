## Problem

A name, note or tag in Things 3 that holds U+001F or U+001E changes how the output of a read script is cut into records. The record is left out without a word, or a text written for that purpose is read as a record of its own.

## Root Cause

The read scripts join all values into one text in AppleScript without looking at them, and the parsers leave out every record with another number of fields. A replacement with `text item delimiters` would miss a separator that a combining character follows, because AppleScript takes both for one character.

## Proposed Solution

The scripts return a list of records. The runner takes each value from that list, replaces the two characters by a space, one Unicode scalar at a time, and joins the values as before. A record that still cannot be read makes the call fail.

## Non-Goals

- Lists that change between two reads (#21).
- Commas in tag names (#13).

## Success Criteria

- No text in Things 3 can hide or add a record.
- What cannot be read is an error, never a missing item.

## Impact

- Affected specs: script-text
- Affected code:
  - Modified: Sources/CheThingsMCPCore/Things/AppleScriptRunner.swift, Sources/CheThingsMCPCore/Things/AppleScriptText.swift, Sources/CheThingsMCPCore/Things/ThingsManager.swift, Tests/CheThingsMCPTests/AppleScriptRunnerTests.swift, Tests/CheThingsMCPTests/AppleScriptTextTests.swift, Tests/CheThingsMCPTests/OutputSeparatorTests.swift, Tests/CheThingsMCPTests/LiveThingsQueryTests.swift, Tests/CheThingsMCPTests/ScriptInterpolationGuardTests.swift, CHANGELOG.md
  - New: (none)
  - Removed: (none)
