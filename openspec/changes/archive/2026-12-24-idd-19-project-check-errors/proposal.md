## Problem

`add_todo` with a project reports `Project '…' not found` when the permission is missing, when Things 3 is not running, or after a timeout.

## Root Cause

The script that looks for the project answers `not_found` for every error.

## Proposed Solution

The script counts the projects with that name. None, or error -1728 (no such object), means that the project was not found. Every other error leaves the script with its number, and is reported as for every other script.

## Non-Goals

- `area` and `list_name` have no check of their own.

## Success Criteria

- Errors -1743, -600 and -1712 are not reported as a missing project.

## Impact

- Affected specs: things-unavailable-errors
- Affected code:
  - Modified: Sources/CheThingsMCPCore/Things/ThingsManager.swift, Tests/CheThingsMCPTests/ThingsUnavailableErrorTests.swift, CHANGELOG.md
  - New: (none)
  - Removed: (none)
