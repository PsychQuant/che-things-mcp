## Problem

`add_todo` and `add_project` create the item first and then move it to its area or list. When that place does not exist, the call reports an error, but the item is there. A client that tries again makes a second one. Each item of `create_todos_batch` works in the same way.

## Root Cause

The lines after `make` in the script fail by themselves, and nothing undoes `make`. Only a project is looked up before anything is created (#19).

## Proposed Solution

The tools ask Things 3 for the area or the list before they create anything. Every error of these tools begins with what was created: nothing, the item with its id, or that it is not known. The script hands on the id when a line after `make` fails.

## Non-Goals

- Undoing `make` when a later line fails.
- `update_tag` and the other tools that change several things in one call (#41).
- Giving the id after an Apple Event timed out. The error for a started request stays as it is.

## Success Criteria

- With handlers that stand in for Things 3, a missing area or list creates nothing, and an error after `make` gives the id.

## Impact

- Affected specs: item-creation (new), things-unavailable-errors
- Affected code:
  - New: Tests/CheThingsMCPTests/ItemCreationTests.swift
  - Modified: Sources/CheThingsMCPCore/Things/ThingsManager.swift, Sources/CheThingsMCPCore/Server.swift, Tests/CheThingsMCPTests/ThingsUnavailableErrorTests.swift, Tests/CheThingsMCPTests/AppleScriptDateTests.swift, Tests/CheThingsMCPTests/TagNamesTests.swift, Tests/CheThingsMCPTests/ScriptCompileTests.swift, Tests/CheThingsMCPTests/ScriptInterpolationGuardTests.swift, README.md, CHANGELOG.md
  - Removed: (none)
