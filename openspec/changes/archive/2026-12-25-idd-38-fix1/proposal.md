## Problem

Findings of the first verify round of #38. When Things 3 is not installed, a list of its own is reported as not found. An error after the item was made loses its number, so a stopped Things 3 is not named. The text for a stopped Things 3 says to retry where the words before it say to check first. README, CHANGELOG and spec promise the id of a created item in cases that have none.

## Root Cause

`list` is a word of AppleScript itself, so the question compiles without Things 3, fails with -1728, and the script takes that for a missing list. The script that creates hands on the text of an error only.

## Proposed Solution

A missing place is reported only when Things 3 is installed. The script hands on the number as well, and it is mapped as for every other script. The text for a stopped Things 3 says to open it before trying again. The texts name the cases without an id.

## Non-Goals

- The exception in `script-turns` for a question without an answer (#40).

## Success Criteria

- With handlers that stand in for Things 3, a missing application is named, and no error after or during `make` says to retry.

## Impact

- Affected specs: item-creation
- Affected code:
  - Modified: Sources/CheThingsMCPCore/Things/ThingsManager.swift, Sources/CheThingsMCPCore/Server.swift, Tests/CheThingsMCPTests/ItemCreationTests.swift, Tests/CheThingsMCPTests/AuthTokenTests.swift, README.md, CHANGELOG.md
  - New: (none)
  - Removed: (none)
