## Problem

A date from a read tool is refused in 49 of the 1072 regions that macOS lists when its no-break spaces have become ordinary spaces, which happens when the text is typed anew. The requirement says that the kind of space does not matter. Three sentences of the spec say more than the code does.

## Root Cause

The kind of space is evened out only when the result is compared with the text. The date formatter reads the text before that and accepts only the kind of space it writes.

## Proposed Solution

Read the text a second time with plain spaces on both sides. Say in the spec which times are accepted after a date, that `12.` stands before the month, and that a batch tool refuses one item and goes on.

## Non-Goals

- More forms of dates.

## Success Criteria

- In every region the form of the read tools is read as its day with any one kind of space.

## Impact

- Affected specs: explicit-dates
- Affected code:
  - Modified: Sources/CheThingsMCPCore/Things/AppleScriptDate.swift, Tests/CheThingsMCPTests/AppleScriptDateTests.swift
  - New: (none)
  - Removed: (none)
