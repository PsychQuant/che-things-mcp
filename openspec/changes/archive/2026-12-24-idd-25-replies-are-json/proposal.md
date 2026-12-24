## Problem

`move_todo`, `move_project` and `show_list` answer with text that is not JSON when a name holds a quote, a backslash or a line break.

## Root Cause

The three replies are string literals with the name written into them.

## Proposed Solution

`JSONEncoder`, which the server already uses for to-dos, projects and areas, writes the message of these replies.

## Non-Goals

- The form of the other replies. They hold fixed text, numbers and encoded values.

## Success Criteria

- The three replies are valid JSON for every name, and the message has the name as it was given.

## Impact

- Affected specs: tool-replies (new)
- Affected code:
  - Modified: Sources/CheThingsMCPCore/Server.swift, CHANGELOG.md
  - New: Tests/CheThingsMCPTests/ToolCallTests.swift
  - Removed: (none)
