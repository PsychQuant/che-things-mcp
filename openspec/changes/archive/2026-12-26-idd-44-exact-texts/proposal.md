## Problem

After #38 five texts about the creation of items were not exact, and three texts gave 47 as the number of tools although the server has 48.

- `item-creation` says without exception that the cause of an error after the item was made is named by its number. For a missing permission (-1743) the error gives the text of the system.
- The error for a created item and a stopped Things 3 said `Do not create it again`, and then spoke of trying again.
- `things-unavailable-errors` asks for "project not found" for every -1728. Without Things 3 the error is that it is not installed.
- CHANGELOG promised the id of every created item, and README showed an error that `create_todos_batch` cannot give.
- README, `--help` and the manifest said 47 tools.

## Root Cause

The texts were written before the last corrections of #38, and nothing compared the number of tools in the texts with the list.

## Proposed Solution

Correct the texts. The error for a stopped Things 3 says `Open Things 3 first.`, which is right with and without a created item. The usual text for -1743 asks to retry the call, which is wrong for an item that is there, so the spec names the exception and the code stays.

## Non-Goals

- Any change of when something is created or reported as an error.

## Success Criteria

- No error for a created item speaks of trying again.
- A test fails when README, `--help` or the manifest gives another number than the list of tools.

## Impact

- Affected specs: item-creation, things-unavailable-errors
- Affected code:
  - Modified: Sources/CheThingsMCPCore/Things/ThingsManager.swift, Sources/CheThingsMCPCore/Version.swift, Tests/CheThingsMCPTests/ItemCreationTests.swift, Tests/CheThingsMCPTests/ThingsUnavailableErrorTests.swift, Tests/CheThingsMCPTests/PlistAndHelpTests.swift, README.md, CHANGELOG.md, mcpb/manifest.json
  - New: (none)
  - Removed: (none)
