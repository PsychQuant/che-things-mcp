## Problem

An argument of the wrong type is ignored without an error. `add_todo` with a number as `due_date` creates the to-do without a deadline and reports success, `complete_todo` with `"completed": "false"` completes the to-do, and lists lose every element that is not text.

## Root Cause

Every handler reads its arguments with `if case .string(…)` or `compactMap`, which skip a value of another type. The types in the `inputSchema` of the tools are never compared with the arguments.

## Proposed Solution

Before a tool runs, the server compares every given argument with the type in the `inputSchema` of that tool, down into lists and batch items, and refuses a mismatch with an error that names the argument. `null` counts as not given.

## Non-Goals

- Arguments that a tool does not define. They are ignored, as before.
- Values of the right type with a wrong content, such as a date that is not one.

## Success Criteria

- No value of the wrong type is skipped, and nothing is created or changed when there is one.

## Impact

- Affected specs: tool-arguments (new)
- Affected code:
  - Modified: Sources/CheThingsMCPCore/Server.swift, CHANGELOG.md
  - New: Sources/CheThingsMCPCore/ToolArguments.swift, Tests/CheThingsMCPTests/ToolCallTests.swift
  - Removed: (none)
