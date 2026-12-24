## Problem

`get_todos_in_area` returns the projects of the area as if they were to-dos.

## Root Cause

In Things 3 a project is a kind of to-do, so `to dos of area …` lists the projects of the area too.

## Proposed Solution

The tool reads the ids of all projects and leaves out the items with these ids. When the ids cannot be read, the call fails. `get_projects_in_area` lists the projects.

## Non-Goals

- `get_todos_in_project`, `get_projects_in_area` and the lists. They are not changed.

## Success Criteria

- No project is in the result of `get_todos_in_area`.

## Impact

- Affected specs: area-to-dos (new)
- Affected code:
  - Modified: Sources/CheThingsMCPCore/Things/ThingsManager.swift, Sources/CheThingsMCPCore/Server.swift, Tests/CheThingsMCPTests/BulkReadScriptTests.swift, Tests/CheThingsMCPTests/OutputSeparatorTests.swift, Tests/CheThingsMCPTests/ScriptCompileTests.swift, README.md, CHANGELOG.md
  - New: Tests/CheThingsMCPTests/AreaToDosTests.swift
  - Removed: (none)
