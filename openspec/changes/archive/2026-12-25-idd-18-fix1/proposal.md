## Problem

The first review of the change for #18 and #15 found sentences of the specification that the program did not keep, one behaviour that no requirement stated, and a way of storing the token that fails when the user copies the command.

## Root Cause

- The server turns off the dialogs of the keychain; only a code comment said so.
- `set_auth_token` looked at the text before it looked for a token, so a text that is not a token hid how to change the one that is there.
- `pbpaste` reads the clipboard when the command runs. A command that was copied has taken the place of the token by then.
- Standard input that cannot be read raised an exception that Swift cannot catch.

## Proposed Solution

The specification states the dialogs. `set_auth_token` looks for a token first. `check_auth_status` gives the command for a stored token as well. In a terminal, `--store-auth-token` asks for the token after it has started and does not show it. Input that cannot be read ends with exit code 1.

## Non-Goals

- Another way for a tool to replace a token.

## Success Criteria

- Copying the command, and then the token, works.
- Every error of `set_auth_token` with a token present says how the user changes it.

## Impact

- Affected specs: auth-token
- Affected code:
  - Modified: Sources/CheThingsMCPCore/Auth/AuthTokens.swift, Sources/CheThingsMCPCore/Server.swift, Sources/CheThingsMCPCore/Version.swift, Sources/CheThingsMCP/main.swift, Tests/CheThingsMCPTests/AuthTokenTests.swift, README.md, PRIVACY.md, mcpb/PRIVACY.md, CHANGELOG.md
  - New: (none)
  - Removed: (none)
