## Problem

A read tool that asks for the project or area of a to-do, the area of a project or the parent of a tag takes every error for "none". When Things 3 does not answer, the tool returns names that are missing, and nobody sees it (#39). `script-turns`, README and CHANGELOG do not fit the code: the error for a call that was not started names a cause that can be wrong, the spec does not name the questions before something is created, and the texts give the 120 seconds to one turn instead of the whole call (#40). `auth-token` does not name `-v` and `-h` (#36).

## Root Cause

The scripts have a `try` that does not look at the number of the error. The texts were written before the cases they leave out.

## Proposed Solution

In each of these reads, -1712, -600, -609 and -1743 end the script and are reported as for every other script. Every other error counts as empty, as before. The error for a call that was not started says that Things 3 was busy or did not answer in time. The specs and texts name what they left out.

## Non-Goals

- To count only the number for "no project" as empty. It is -1728 where it was measured, one item at a time in Things 3.25; whether only that number counts is left to #43.

## Success Criteria

- With values that stand in for the answers of Things 3, each of the four numbers is reported in each of these reads, and other numbers leave the name empty.

## Impact

- Affected specs: read-errors, script-turns, auth-token
- Affected code:
  - New: Tests/CheThingsMCPTests/ReadErrorTests.swift
  - Modified: Sources/CheThingsMCPCore/Things/ThingsManager.swift, Tests/CheThingsMCPTests/ScriptQueueTests.swift, Tests/CheThingsMCPTests/BulkReadScriptTests.swift, Tests/CheThingsMCPTests/ScriptInterpolationGuardTests.swift, README.md, CHANGELOG.md
  - Removed: (none)
