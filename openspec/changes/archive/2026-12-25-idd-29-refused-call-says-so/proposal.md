## Problem

One value of the wrong type refuses a whole batch, but the client is not told. The error names the place of the value and does not say that nothing was done, and the description of `create_todos_batch` promises a result for each item. A client could send only the named item again and lose the others. The error for binary data says of every text that begins with `data:` and has a comma what the MCP library does with most of them.

## Root Cause

The error of the type check was written for one value. The refusal of the whole call is in the spec and in the CHANGELOG only.

## Proposed Solution

The error of the type check ends with a sentence that the whole call was refused and nothing was done. The description of `create_todos_batch` and the README say the same. The error for binary data says "most text".

## Non-Goals

- Another behaviour. One value of the wrong type still refuses the whole call.
- Other errors that end a whole call, such as a missing required argument.

## Success Criteria

- A client that reads only the error knows that no item was handled.

## Impact

- Affected specs: tool-arguments
- Affected code:
  - Modified: Sources/CheThingsMCPCore/ToolArguments.swift, Sources/CheThingsMCPCore/Server.swift, Tests/CheThingsMCPTests/ToolCallTests.swift, README.md, CHANGELOG.md
  - New: (none)
  - Removed: (none)
