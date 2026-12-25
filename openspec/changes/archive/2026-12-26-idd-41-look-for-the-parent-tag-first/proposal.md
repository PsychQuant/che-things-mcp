## Problem

`update_tag` with `name` and `parent_tag` sets the name first. When the parent tag does not exist, the call ends with a script error, but the tag has its new name already, and the error does not say so. The other tools that change several things of one item have the same gap when a later change fails.

## Root Cause

The changes stand one after the other in one script. Nothing undoes the first ones when a later one fails, the script hands on only the error of the last one, and the parent tag is named for the first time in the second change.

## Proposed Solution

The script looks for the parent tag before the first change. It counts the changes that were made; an error after the first one says that a part of the changes may have been made.

## Non-Goals

- Undoing changes that were made.
- `add_tag`: it looks for the parent before it makes the tag already.

## Success Criteria

- With handlers that stand in for Things 3, a missing parent tag changes nothing, and an error in the second change is told apart from one in the first.

## Impact

- Affected specs: item-changes
- Affected code:
  - Modified: Sources/CheThingsMCPCore/Things/ThingsManager.swift, Tests/CheThingsMCPTests/ScriptInterpolationGuardTests.swift, CHANGELOG.md
  - New: Tests/CheThingsMCPTests/ItemChangeTests.swift
  - Removed: (none)
